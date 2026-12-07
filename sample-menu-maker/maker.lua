-- Kontakt Sample Menu Builder
-- Requires full Kontakt 8.14.1 or above with developer features enabled (via Kontakt > Options).

local dialogs = require("dialogs")
local menu = require("sample_menu")

local M = {}

local SAMPLE_EXTENSIONS = {
    [".wav"] = true,
    [".aif"] = true,
    [".aiff"] = true,
}


--------------------------------------------------------------------------------
-- Sample Discovery
--------------------------------------------------------------------------------

-- Finds all audio sample files in the current directory and returns a sorted
-- list of sample file paths.
local function collect_samples(fs, directory)
    local samples = {}

    for _, path in fs.directory(directory) do
        local filename = fs.filename(path)
        local extension = fs.extension(path):lower()

        if filename:sub(1, 1) ~= "."
            and SAMPLE_EXTENSIONS[extension] then

            samples[#samples + 1] = path
        end
    end

    table.sort(samples, function(a, b)
        return menu.compare_filenames(
            fs.filename(a),
            fs.filename(b)
        )
    end)

    return samples
end


--------------------------------------------------------------------------------
-- MIDI Note Mapping
--------------------------------------------------------------------------------

-- Builds planned mapping of sample files to MIDI notes across 1+ NKIs that will
-- be created.
local function build_plan(fs, samples, source_dir, output_dir)
    local folder_name = fs.filename(
        source_dir:gsub("[/\\]+$", "")
    )

    local plan = menu.build_plan(
        samples,
        menu.instrument_base_name(folder_name)
    )

    for _, entry in ipairs(plan) do
        entry.output_path = fs.join(
            output_dir, entry.name .. ".nki"
        )
    end

    return plan
end

local function assert_file_doesnt_exist(fs, path)
    assert(
        not fs.exists(path),
        "File already exists:\n" .. path
    )
end

local function validate_plan(fs, plan)
    for _, entry in ipairs(plan) do
        assert_file_doesnt_exist(fs, entry.output_path)
    end
end

local function print_plan(plan, log)
    for _, entry in ipairs(plan) do
        local count = #entry.samples
        local first_note = entry.first_note
        local last_note = first_note + count - 1

        log(string.format(
            "%s: %d samples, %s (%d) to %s (%d)",
            entry.name,
            count,
            menu.note_name(first_note),
            first_note,
            menu.note_name(last_note),
            last_note
        ))

        log("  Output: " .. entry.output_path)
    end
end


--------------------------------------------------------------------------------
-- NKI Instrument Generation
--------------------------------------------------------------------------------

local function validate_template(kt, instrument)
    assert(
        kt.get_num_groups(instrument) == 1,
        "Template must contain exactly one group."
    )

    assert(
        kt.get_num_zones(instrument) == 0,
        "Template must not contain any sample zones."
    )

    assert(
        kt.get_group_playback_mode(instrument, 0) == "dfd",
        "Template must use DFD playback mode."
    )
end

local function map_sample(kt, instrument, sample_path, note)
    local zone = kt.add_zone(instrument, 0, sample_path)

    kt.set_zone_geometry(instrument, zone, {
        root_key = note,
        low_key = note,
        high_key = note,
        low_velocity = 1,
        high_velocity = 127,
        low_key_fade = 0,
        high_key_fade = 0,
        low_velocity_fade = 0,
        high_velocity_fade = 0,
    })

    kt.set_zone_tune(instrument, zone, 0)
    kt.set_zone_volume(instrument, zone, 0)
    kt.set_zone_pan(instrument, zone, 0)
end

local function read_file(path)
    local file = assert(io.open(path, "rb"))
    local contents, err = file:read("*a")
    file:close()

    return assert(contents, err)
end

local function install_ksp_script(kt, instrument, ksp_source)
    kt.set_instrument_script_source(instrument, 0, ksp_source)
    kt.set_instrument_script_name(instrument, 0, "Sample Menu")
    kt.set_instrument_script_bypassed(instrument, 0, false)
end

local function generate_instrument(
    kt, fs, entry, template_path, ksp_source, output_paths
)
    local instrument = kt.load_instrument(template_path)

    assert(
        type(instrument) == "number" and instrument >= 0,
        "Failed to load template instrument."
    )

    local ok, err = pcall(function()
        validate_template(kt, instrument)

        kt.set_instrument_name(instrument, entry.name)

        for i, sample_path in ipairs(entry.samples) do
            map_sample(
                kt,
                instrument,
                sample_path,
                entry.first_note + i - 1
            )
        end

        install_ksp_script(kt, instrument, ksp_source)

        -- Recheck just in case the destination changed.
        assert_file_doesnt_exist(fs, entry.output_path)

        kt.save_instrument(
            instrument,
            entry.output_path,
            {
                mode = "patch",
                absolute_paths = true,
                compress_samples = false,
            }
        )

        assert(
            fs.exists(entry.output_path),
            "Failed to save:\n" .. entry.output_path
        )
        output_paths[#output_paths + 1] = entry.output_path
    end)

    -- Clean up after success or failure without masking the original error if
    -- removal also fails.
    local removed, removal_err = pcall(
        kt.remove_instrument, instrument
    )

    if not ok then
        local message = tostring(err)

        if not removed then
            message = message
                .. "\nInstrument cleanup also failed: "
                .. tostring(removal_err)
        end

        error(message, 0)
    end

    if not removed then
        error(
            "Instrument cleanup failed: "
                .. tostring(removal_err),
            0
        )
    end
end


--------------------------------------------------------------------------------
-- Sample Menu Maker
--------------------------------------------------------------------------------

function M.run(kt, fs, select_folders, log, read)
    -- Support test environment fakes.
    log = log or print
    read = read or read_file

    local template_path = fs.join(kt.script_path, "template.nki")
    assert(
        fs.exists(template_path),
        "Template not found:\n" .. template_path
    )

    local ksp_path = fs.join(kt.script_path, "sample_menu.ksp")
    assert(
        fs.exists(ksp_path),
        "KSP script not found:\n" .. ksp_path
    )
    local ksp_source = read(ksp_path)

    local source_dir, output_dir = select_folders()
    if not source_dir or not output_dir then
        log("Sample menu generation cancelled.")
        return {}
    end

    assert(
        fs.is_absolute(source_dir) and fs.exists(source_dir),
        "Invalid source directory:\n" .. source_dir
    )

    assert(
        fs.is_absolute(output_dir) and fs.exists(output_dir),
        "Invalid output directory:\n" .. output_dir
    )

    local samples = collect_samples(fs, source_dir)

    assert(
        #samples > 0,
        "No supported audio files found:\n" .. source_dir
    )

    local plan = build_plan(
        fs, samples, source_dir, output_dir
    )

    validate_plan(fs, plan)

    log(string.format(
        "Found %d samples. Generating %d NKI instrument(s).",
        #samples, #plan
    ))

    if #plan > 1 then
        log("Splitting samples into multiple NKIs.")
    end

    print_plan(plan, log)

    local output_paths = {}

    for _, entry in ipairs(plan) do
        local ok, err = pcall(
            generate_instrument,
            kt,
            fs,
            entry,
            template_path,
            ksp_source,
            output_paths
        )

        if not ok then
            local message = string.format(
                "Failed to generate %s.\n"
                    .. "Completed %d of %d instruments.\n%s",
                entry.name,
                #output_paths,
                #plan,
                tostring(err)
            )

            if #output_paths > 0 then
                message = message
                    .. "\n\nSuccessfully saved:\n"
                    .. table.concat(output_paths, "\n")
            end

            error(message, 0)
        end

        log("Saved: " .. entry.output_path)
    end

    log(string.format(
        "Done. Generated %d instrument(s) from %d samples.",
        #output_paths, #samples
    ))

    return output_paths
end

function M.run_interactive(kt, fs, dialogs, log, read)
    -- Support test environment fakes.
    log = log or print

    local ok, run_result = pcall(
        M.run,
        kt,
        fs,
        dialogs.select_folders,
        log,
        read
    )

    if not ok then
        local message = tostring(run_result)

        local shown, dialog_err = pcall(
            dialogs.show_message,
            message,
            true
        )

        if not shown then
            message = message
                .. "\n\nUnable to display error dialog: "
                .. tostring(dialog_err)
        end

        error(message, 0)
    end

    local output_paths = run_result
    local count = #output_paths

    -- Cancellation is not an error and needs no dialog.
    if count == 0 then
        return output_paths
    end
    
    -- Successfully generated all NKI instruments.
    local message = string.format(
        "Successfully generated %d instrument%s:\n\n",
        count,
        count == 1 and "" or "s"
    ) .. table.concat(output_paths, "\n")

    local shown, dialog_err = pcall(
        dialogs.show_message,
        message,
        false
    )

    if not shown then
        log(message)
        log("Unable to display success dialog: "
            .. tostring(dialog_err))
    end

    return output_paths
end


-- Importing this file as a module must not execute it.
if ... ~= "maker" then
    M.run_interactive(
        Kontakt,
        Filesystem,
        dialogs
    )
end


return M
