local lu = require("luaunit")
local dialogs = require("dialogs")


--------------------------------------------------------------------------------
-- PowerShell Detection
--------------------------------------------------------------------------------

TestPowerShell = {}

function TestPowerShell:test_prefer_modern_powershell()
    -- Simulate both being available.
    local executable = dialogs.find_powershell(
        function() return true end
    )

    lu.assertEquals(executable, "pwsh.exe")
end

function TestPowerShell:test_modern_only()
    -- Simulate only modern `pwsh.exe` being available.
    local executable = dialogs.find_powershell(
        function(name)
            return name == "pwsh.exe"
        end
    )

    lu.assertEquals(executable, "pwsh.exe")
end

function TestPowerShell:test_legacy_fallback()
    -- Simulate only legacy `powershell.exe` being available.
    local executable = dialogs.find_powershell(
        function(name)
            return name == "powershell.exe"
        end
    )

    lu.assertEquals(executable, "powershell.exe")
end

function TestPowerShell:test_no_powershell()
    -- Simulate neither being available.
    lu.assertErrorMsgContains(
        "PowerShell not found",
        dialogs.find_powershell,
        function() return false end
    )
end


--------------------------------------------------------------------------------
-- Folder Selection Dialogs Response Parsing
--------------------------------------------------------------------------------

TestDialogResponse = {}

function TestDialogResponse:test_macos_paths()
    local source, output = dialogs.parse_dialog_response(
        "OK\n/Volumes/Samples/Kicks\n/Volumes/NKIs\n"
    )

    lu.assertEquals(source, "/Volumes/Samples/Kicks")
    lu.assertEquals(output, "/Volumes/NKIs")
end

function TestDialogResponse:test_windows_paths()
    local source, output = dialogs.parse_dialog_response(
        "OK\r\nD:\\Sample Library\\Kicks\r\nD:\\NKIs\r\n"
    )

    lu.assertEquals(source, "D:\\Sample Library\\Kicks")
    lu.assertEquals(output, "D:\\NKIs")
end

function TestDialogResponse:test_same_directory_for_both()
    local path = "/Samples/Kicks"

    local source, output = dialogs.parse_dialog_response(
        "OK\n" .. path .. "\n" .. path .. "\n"
    )

    lu.assertEquals(source, path)
    lu.assertEquals(output, path)
end

function TestDialogResponse:test_network_share()
    local path = [[\\Server\Samples\Kicks]]

    local source, output = dialogs.parse_dialog_response(
        "OK\r\n" .. path .. "\r\n" .. path .. "\r\n"
    )

    lu.assertEquals(source, path)
    lu.assertEquals(output, path)
end

function TestDialogResponse:test_root_directories()
    local cases = {
        "/",
        "D:\\",
        [[\\Server\Samples\]],
    }

    for _, path in ipairs(cases) do
        local source, output = dialogs.parse_dialog_response(
            "OK\n" .. path .. "\n" .. path .. "\n"
        )

        lu.assertEquals(source, path)
        lu.assertEquals(output, path)
    end
end

function TestDialogResponse:test_trailing_separators()
    local cases = {
        "/Volumes/Samples/Kicks/",
        "D:\\Samples\\Kicks\\",
    }

    for _, path in ipairs(cases) do
        local source, output = dialogs.parse_dialog_response(
            "OK\n" .. path .. "\n" .. path .. "\n"
        )

        lu.assertEquals(source, path)
        lu.assertEquals(output, path)
    end
end

function TestDialogResponse:test_unicode_paths()
    local cases = {
        "/Samples/Percusión/太鼓",
        [[D:\Samples\Batterie électronique\太鼓]],
        "/Samples/Drums 🥁",
    }

    for _, path in ipairs(cases) do
        local source, output = dialogs.parse_dialog_response(
            "OK\n" .. path .. "\n" .. path .. "\n"
        )

        lu.assertEquals(source, path)
        lu.assertEquals(output, path)
    end
end

function TestDialogResponse:test_special_characters()
    local cases = {
        "/Samples/Drums & Percussion (2026)",
        "/Samples/John's Kicks",
        "/Samples/$pecial [FX]",
        "/Samples/100% Analog!",
        [[D:\Samples\Drums & Bass (2026)]],
    }

    for _, path in ipairs(cases) do
        local source, output = dialogs.parse_dialog_response(
            "OK\n" .. path .. "\n" .. path .. "\n"
        )

        lu.assertEquals(source, path)
        lu.assertEquals(output, path)
    end
end

function TestDialogResponse:test_preserve_whitespace()
    local source_path = "/Samples/ Kicks "
    local output_path = "/Samples/  Generated NKIs  "

    local source, output = dialogs.parse_dialog_response(
        "OK\n" .. source_path .. "\n" .. output_path .. "\n"
    )

    lu.assertEquals(source, source_path)
    lu.assertEquals(output, output_path)
end

function TestDialogResponse:test_no_final_newline()
    local source, output = dialogs.parse_dialog_response(
        "OK\n/Source\n/Output"
    )

    lu.assertEquals(source, "/Source")
    lu.assertEquals(output, "/Output")
end

function TestDialogResponse:test_cancellation()
    local cases = {
        "CANCEL",
        "CANCEL\n",
        "CANCEL\r\n",
    }

    for _, response in ipairs(cases) do
        local source, output = dialogs.parse_dialog_response(response)

        lu.assertNil(source)
        lu.assertNil(output)
    end
end

function TestDialogResponse:test_invalid_responses()
    local cases = {
        "",
        "\n",
        "OK",
        "OK\n",
        "OK\n/Source\n",
        "OK\n\n/Output\n",
        "OK\n/Source\n\n",
        "OK\n/Source\n\n/Output\n",
        "OK\n/Source\n/Output\n/Extra\n",
        "OK\n/Source\n/Output\n\n",
        "\nOK\n/Source\n/Output\n",
        "OK\n/Source\rFolder\n/Output\n",
        "OK\n/Source\0Folder\n/Output\n",
        "CANCEL\nUnexpected\n",
        "CANCEL\n\n",
        "ERROR\n",
        "Unexpected output\nOK\n/Source\n/Output\n",
    }

    for _, response in ipairs(cases) do
        lu.assertErrorMsgContains(
            "Unexpected folder dialog response",
            dialogs.parse_dialog_response,
            response
        )
    end
end

function TestDialogResponse:test_invalid_response_types()
    lu.assertErrorMsgContains(
        "Unexpected folder dialog response",
        dialogs.parse_dialog_response,
        nil
    )

    lu.assertErrorMsgContains(
        "Unexpected folder dialog response",
        dialogs.parse_dialog_response,
        123
    )

    lu.assertErrorMsgContains(
        "Unexpected folder dialog response",
        dialogs.parse_dialog_response,
        {}
    )
end
