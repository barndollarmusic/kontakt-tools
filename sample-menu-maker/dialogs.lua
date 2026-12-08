-- Utilities for OS-specific modal dialogs.

local M = {}


--------------------------------------------------------------------------------
-- macOS
--------------------------------------------------------------------------------

local function select_folders_macos()
    return [[
/usr/bin/osascript -e '
try
    set sourceFolder to choose folder ¬
        with prompt "Select source sample folder"

    set outputFolder to choose folder ¬
        with prompt "Select destination for NKI files" ¬
        default location sourceFolder

    return "OK" & linefeed & ¬
        (POSIX path of sourceFolder) & linefeed & ¬
        (POSIX path of outputFolder)

on error errMsg number errNum
    if errNum is -128 then
        return "CANCEL"
    end if
    error errMsg number errNum
end try
'
]]
end

local function shell_quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function show_message_macos(message, is_error)
    local script = [[
on run argv
    set messageText to item 1 of argv

    if item 2 of argv is "error" then
        display dialog messageText ¬
            with title "Sample Menu Maker" ¬
            buttons {"OK"} default button "OK" ¬
            with icon stop
    else
        display dialog messageText ¬
            with title "Sample Menu Maker" ¬
            buttons {"OK"} default button "OK" ¬
            with icon note
    end if
end run
]]

    local command = "/usr/bin/osascript -e "
        .. shell_quote(script)
        .. " -- "
        .. shell_quote(message)
        .. " "
        .. shell_quote(is_error and "error" or "info")
        .. " >/dev/null"

    local ok = os.execute(command)

    assert(
        ok == true or ok == 0,
        "Unable to display message dialog."
    )
end


--------------------------------------------------------------------------------
-- Windows
--------------------------------------------------------------------------------

local function executable_exists(executable)
    local ok = os.execute("where.exe /q " .. executable)
    return ok == true or ok == 0
end

function M.find_powershell(exists)
    exists = exists or executable_exists

    for _, executable in ipairs({
        "pwsh.exe",
        "powershell.exe",
    }) do
        if exists(executable) then
            return executable
        end
    end

    error(
        "PowerShell not found. "
        .. "Install PowerShell 7 or enable "
        .. "Windows PowerShell 5.1.",
        0
    )
end

local function select_folders_windows()
    local executable = M.find_powershell()

    local script = [[
        $ErrorActionPreference = 'Stop';

        Add-Type -AssemblyName System.Windows.Forms;

        [Console]::OutputEncoding =
            [System.Text.UTF8Encoding]::new($false);

        $dialog =
            [System.Windows.Forms.FolderBrowserDialog]::new();

        try {
            $dialog.Description =
                'Select source sample folder';

            $dialog.ShowNewFolderButton = $false;

            if ($dialog.ShowDialog() -ne 'OK') {
                [Console]::WriteLine('CANCEL');
                return;
            };

            $source = $dialog.SelectedPath;

            $dialog.Description =
                'Select destination for NKI files';

            $dialog.ShowNewFolderButton = $true;
            $dialog.SelectedPath = $source;

            if ($dialog.ShowDialog() -ne 'OK') {
                [Console]::WriteLine('CANCEL');
                return;
            };

            [Console]::WriteLine('OK');
            [Console]::WriteLine($source);
            [Console]::WriteLine($dialog.SelectedPath);
        }
        finally {
            $dialog.Dispose();
        }
    ]]

    script = script:gsub("%s+", " ")

    return executable
        .. ' -NoProfile -NoLogo -STA -Command "'
        .. script .. '"'
end

local function show_message_windows(message, is_error)
    local executable = M.find_powershell()

    local script = [[
        $ErrorActionPreference = 'Stop';

        Add-Type -AssemblyName System.Windows.Forms;

        $reader = [System.IO.StreamReader]::new(
            [Console]::OpenStandardInput(),
            [System.Text.Encoding]::UTF8
        );

        $message = $reader.ReadToEnd();
        $reader.Dispose();

        [void][System.Windows.Forms.MessageBox]::Show(
            $message,
            'Sample Menu Maker',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::ICON_TYPE
        );
    ]]

    script = script:gsub(
        "ICON_TYPE",
        is_error and "Error" or "Information"
    )

    script = script:gsub("%s+", " ")

    local command = executable
        .. ' -NoProfile -NoLogo -STA -Command "'
        .. script .. '"'

    local pipe = assert(
        io.popen(command, "w"),
        "Unable to launch message dialog."
    )

    local written, write_err = pipe:write(message)
    local ok, reason, status = pipe:close()

    assert(written, write_err)

    if ok ~= true and ok ~= 0 then
        error(
            "Message dialog failed: "
            .. tostring(reason)
            .. " " .. tostring(status),
            0
        )
    end
end

--------------------------------------------------------------------------------
-- Response Handling
--------------------------------------------------------------------------------

-- Returns pair of selected source and output folders (or `nil, nil` if the
-- dialogs were cancelled).
function M.parse_dialog_response(result)
    assert(
        type(result) == "string",
        "Unexpected folder dialog response."
    )

    -- Normalize line endings and remove one final newline.
    result = result:gsub("\r\n", "\n")
    result = result:gsub("\n$", "")

    if result == "CANCEL" then
        return nil, nil
    end

    local source, output = result:match(
        "^OK\n([^\r\n%z]+)\n([^\r\n%z]+)$"
    )

    assert(
        source and output,
        "Unexpected folder dialog response."
    )

    return source, output
end


--------------------------------------------------------------------------------
-- Cross-Platform Dialog API
--------------------------------------------------------------------------------

-- Prompts user to select sample source and NKI output folders; returns pair of
-- selected source and output folders (or `nil, nil` if the dialogs were
-- cancelled).
function M.select_folders()
    local command

    if Kontakt.macos then
        command = select_folders_macos()
    elseif Kontakt.windows then
        command = select_folders_windows()
    else
        error("Unsupported operating system.", 0)
    end

    local pipe = assert(
        io.popen(command, "r"),
        "Unable to launch folder selection dialog."
    )

    local result = pipe:read("*a")
    local ok, reason, status = pipe:close()

    if ok ~= true and ok ~= 0 then
        error(
            "Folder selection dialog failed: "
            .. tostring(reason)
            .. " " .. tostring(status),
            0
        )
    end

    return M.parse_dialog_response(result)
end

-- Displays an information or error message dialog to the user.
function M.show_message(message, is_error)
    if Kontakt.macos then
        show_message_macos(message, is_error)
    elseif Kontakt.windows then
        show_message_windows(message, is_error)
    else
        error("Unsupported operating system.", 0)
    end
end


return M
