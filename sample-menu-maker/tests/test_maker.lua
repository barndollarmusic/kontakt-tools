
local lu = require("luaunit")
local maker = require("maker")


--------------------------------------------------------------------------------
-- Test Fixture Utilities
--------------------------------------------------------------------------------

local function build_sample_path_list(count)
    local samples = {}

    for i = 1, count do
        samples[i] = string.format(
            "/Samples/Kicks/Kick %03d.wav", i
        )
    end

    return samples
end

local KSP_SOURCE = [[
on init
    message("Test script")
end on
]]

local function fixture(samples)
    local f = {
        source_dir = "/Samples/Kicks",
        output_dir = "/Output",

        files = {
            ["/Samples/Kicks"] = true,
            ["/Output"] = true,
            ["/Tool/template.nki"] = true,
            ["/Tool/sample_menu.ksp"] = true,
        },

        samples = samples or build_sample_path_list(1),

        instruments = {},
        removed = {},
        saved = {},
        messages = {},
    }

    -- Minimal fake filesystem for test control.
    f.fs = {
        join = function(...)
            return table.concat({...}, "/")
        end,

        filename = function(path)
            return path:match("([^/]+)$") or ""
        end,

        extension = function(path)
            return path:match("(%.[^./]+)$") or ""
        end,

        exists = function(path)
            return f.files[path] == true
        end,

        is_absolute = function(path)
            return path:sub(1, 1) == "/"
        end,

        directory = function()
            return ipairs(f.samples)
        end,
    }

    -- Minimal fake Kontakt for test control.
    local kt = {
        script_path = "/Tool",
    }

    f.kt = kt

    function kt.load_instrument(path)
        local instrument = {
            template = path,
            zones = {},
        }

        f.instruments[#f.instruments + 1] = instrument

        -- Use nonzero instrument indices to catch accidental assumptions that
        -- the multi rack is initially empty.
        return #f.instruments
    end

    function kt.get_num_groups()
        return 1
    end

    function kt.get_num_zones(index)
        return #f.instruments[index].zones
    end

    function kt.get_group_playback_mode()
        return "dfd"
    end

    function kt.set_instrument_name(index, name)
        f.instruments[index].name = name
    end

    function kt.add_zone(index, group, path)
        local zones = f.instruments[index].zones

        zones[#zones + 1] = {
            group = group,
            path = path,
        }

        -- Kontakt zone indices are zero-based.
        return #zones - 1
    end

    function kt.set_zone_geometry(index, zone, geometry)
        f.instruments[index].zones[zone + 1].geometry =
            geometry
    end

    function kt.set_zone_tune(index, zone, tune)
        f.instruments[index].zones[zone + 1].tune = tune
    end

    function kt.set_zone_volume(index, zone, volume)
        f.instruments[index].zones[zone + 1].volume = volume
    end

    function kt.set_zone_pan(index, zone, pan)
        f.instruments[index].zones[zone + 1].pan = pan
    end

    function kt.set_instrument_script_source(index, slot, source)
        f.instruments[index].script = {
            slot = slot,
            source = source,
        }
    end

    function kt.set_instrument_script_name(index, slot, name)
        f.instruments[index].script.name = name
    end

    function kt.set_instrument_script_bypassed(
        index, slot, bypassed
    )
        f.instruments[index].script.bypassed = bypassed
    end

    function kt.save_instrument(index, path, options)
        f.saved[#f.saved + 1] = {
            instrument = index,
            path = path,
            options = options,
        }

        f.files[path] = true
    end

    function kt.remove_instrument(index)
        f.removed[#f.removed + 1] = index
    end

    -- Invoke Sample Menu Maker script; returns number of output NKI paths.
    function f.run()
        local output_paths = maker.run(
            kt,
            f.fs,
            function()
                return f.source_dir, f.output_dir
            end,
            function(message)
                f.messages[#f.messages + 1] = message
            end,
            function(path)
                lu.assertEquals(path, "/Tool/sample_menu.ksp")
                return KSP_SOURCE
            end
        )
        return #output_paths
    end

    return f
end


--------------------------------------------------------------------------------
-- Sample Discovery and Output Paths
--------------------------------------------------------------------------------

TestMaker = {}

function TestMaker:test_filter_and_sort_samples()
    local f = fixture({
        "/Samples/Kicks/Kick 10.WAV",
        "/Samples/Kicks/Kick 2.wav",
        "/Samples/Kicks/Kick 3.aiff",
        "/Samples/Kicks/Kick 1.AIF",
        "/Samples/Kicks/.Hidden.wav",
        "/Samples/Kicks/Existing.nki",
        "/Samples/Kicks/README.txt",
        "/Samples/Kicks/.DS_Store",
    })

    lu.assertEquals(f.run(), 1)

    local paths = {}

    for _, zone in ipairs(f.instruments[1].zones) do
        paths[#paths + 1] = zone.path
    end

    lu.assertEquals(paths, {
        "/Samples/Kicks/Kick 1.AIF",
        "/Samples/Kicks/Kick 2.wav",
        "/Samples/Kicks/Kick 3.aiff",
        "/Samples/Kicks/Kick 10.WAV",
    })
end

function TestMaker:test_same_source_and_output_directory()
    local f = fixture({
        "/Samples/Kicks/Kick 1.wav",
        "/Samples/Kicks/Other Menu.nki",
    })

    f.output_dir = f.source_dir

    lu.assertEquals(f.run(), 1)
    lu.assertEquals(#f.instruments[1].zones, 1)

    lu.assertEquals(
        f.saved[1].path,
        "/Samples/Kicks/Kicks.nki"
    )
end

function TestMaker:test_folder_with_trailing_separator()
    local f = fixture()

    f.source_dir = "/Samples/Kicks/"
    f.files[f.source_dir] = true

    lu.assertEquals(f.run(), 1)
    lu.assertEquals(f.instruments[1].name, "Kicks")
end

function TestMaker:test_no_supported_samples()
    local f = fixture({
        "/Samples/Kicks/README.txt",
        "/Samples/Kicks/Existing.nki",
    })

    lu.assertErrorMsgContains(
        "No supported audio files found",
        f.run
    )

    lu.assertEquals(#f.instruments, 0)
    lu.assertEquals(#f.saved, 0)
end

function TestMaker:test_cancellation()
    local f = fixture()

    f.source_dir = nil
    f.output_dir = nil

    lu.assertEquals(f.run(), 0)
    lu.assertEquals(#f.instruments, 0)
    lu.assertEquals(#f.saved, 0)
end


--------------------------------------------------------------------------------
-- Output Protection
--------------------------------------------------------------------------------

function TestMaker:test_existing_output_file()
    local f = fixture()

    f.files["/Output/Kicks.nki"] = true

    lu.assertErrorMsgContains(
        "File already exists",
        f.run
    )

    lu.assertEquals(#f.instruments, 0)
    lu.assertEquals(#f.saved, 0)
end

function TestMaker:test_existing_file_later_in_batch()
    local f = fixture(build_sample_path_list(177))

    f.files["/Output/Kicks 03.nki"] = true

    lu.assertErrorMsgContains(
        "/Output/Kicks 03.nki",
        f.run
    )

    -- The entire batch must be validated before any instruments are created.
    lu.assertEquals(#f.instruments, 0)
    lu.assertEquals(#f.saved, 0)
end

function TestMaker:test_output_appears_during_generation()
    local f = fixture()

    local install_script = f.kt.set_instrument_script_source

    f.kt.set_instrument_script_source = function(...)
        install_script(...)

        -- Simulate another process creating the output after initial validation
        -- but before saving.
        f.files["/Output/Kicks.nki"] = true
    end

    lu.assertErrorMsgContains(
        "File already exists",
        f.run
    )

    lu.assertEquals(#f.saved, 0)
    lu.assertEquals(f.removed, {1})
end


--------------------------------------------------------------------------------
-- Template Validation
--------------------------------------------------------------------------------

function TestMaker:test_invalid_template()
    -- Override specific fake Kontakt state accessors to test failure modes.
    local cases = {
        {
            "get_num_groups",
            2,
            "exactly one group",
        },
        {
            "get_num_zones",
            1,
            "must not contain any sample zones",
        },
        {
            "get_group_playback_mode",
            "sampler",
            "must use DFD playback mode",
        },
    }

    for _, case in ipairs(cases) do
        local f = fixture()

        f.kt[case[1]] = function()
            return case[2]
        end

        lu.assertErrorMsgContains(case[3], f.run)

        lu.assertEquals(#f.saved, 0)
        lu.assertEquals(f.removed, {1})
    end
end

function TestMaker:test_missing_resource_files()
    local cases = {
        {
            "/Tool/template.nki",
            "Template not found",
        },
        {
            "/Tool/sample_menu.ksp",
            "KSP script not found",
        },
    }

    for _, case in ipairs(cases) do
        local f = fixture()

        f.files[case[1]] = nil

        lu.assertErrorMsgContains(case[2], f.run)

        lu.assertEquals(#f.instruments, 0)
        lu.assertEquals(#f.saved, 0)
    end
end


--------------------------------------------------------------------------------
-- NKI Instrument Generation
--------------------------------------------------------------------------------

function TestMaker:test_zone_mapping()
    local f = fixture(build_sample_path_list(3))

    lu.assertEquals(f.run(), 1)

    local zones = f.instruments[1].zones

    lu.assertEquals(#zones, 3)

    for i, zone in ipairs(zones) do
        local note = 35 + i

        lu.assertEquals(zone.group, 0)
        lu.assertEquals(zone.path, f.samples[i])

        lu.assertEquals(zone.geometry, {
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

        lu.assertEquals(zone.tune, 0)
        lu.assertEquals(zone.volume, 0)
        lu.assertEquals(zone.pan, 0)
    end
end

function TestMaker:test_script_installation()
    local f = fixture()

    lu.assertEquals(f.run(), 1)

    lu.assertEquals(f.instruments[1].script, {
        slot = 0,
        source = KSP_SOURCE,
        name = "Sample Menu",
        bypassed = false,
    })
end

function TestMaker:test_patch_only_save()
    local f = fixture()

    lu.assertEquals(f.run(), 1)

    lu.assertEquals(#f.saved, 1)
    lu.assertEquals(f.saved[1].path, "/Output/Kicks.nki")

    lu.assertEquals(f.saved[1].options, {
        mode = "patch",
        absolute_paths = true,
        compress_samples = false,
    })
end

function TestMaker:test_split_batch()
    local f = fixture(build_sample_path_list(89))

    lu.assertEquals(f.run(), 2)
    lu.assertEquals(#f.instruments, 2)
    lu.assertEquals(#f.saved, 2)

    lu.assertEquals(f.saved[1].path, "/Output/Kicks 01.nki")
    lu.assertEquals(f.saved[2].path, "/Output/Kicks 02.nki")

    local first = f.instruments[1].zones
    local second = f.instruments[2].zones

    lu.assertEquals(#first, 88)
    lu.assertEquals(#second, 1)

    lu.assertEquals(first[1].geometry.root_key, 21)
    lu.assertEquals(first[88].geometry.root_key, 108)
    lu.assertEquals(second[1].geometry.root_key, 36)

    lu.assertEquals(second[1].path, f.samples[89])

    lu.assertEquals(f.removed, {1, 2})
end


--------------------------------------------------------------------------------
-- Failure Handling and Cleanup
--------------------------------------------------------------------------------

function TestMaker:test_cleanup_after_success()
    local f = fixture()

    lu.assertEquals(f.run(), 1)
    lu.assertEquals(f.removed, {1})
end

function TestMaker:test_cleanup_after_mapping_failure()
    local f = fixture()

    f.kt.add_zone = function()
        error("Simulated sample loading failure")
    end

    lu.assertErrorMsgContains(
        "Simulated sample loading failure",
        f.run
    )

    lu.assertEquals(#f.saved, 0)
    lu.assertEquals(f.removed, {1})
end

function TestMaker:test_cleanup_after_script_failure()
    local f = fixture()

    f.kt.set_instrument_script_source = function()
        error("Simulated script installation failure")
    end

    lu.assertErrorMsgContains(
        "Simulated script installation failure",
        f.run
    )

    lu.assertEquals(#f.saved, 0)
    lu.assertEquals(f.removed, {1})
end

function TestMaker:test_cleanup_after_save_failure()
    local f = fixture()

    f.kt.save_instrument = function()
        error("Simulated save failure")
    end

    lu.assertErrorMsgContains(
        "Simulated save failure",
        f.run
    )

    lu.assertEquals(f.removed, {1})
end

function TestMaker:test_missing_output_after_save()
    local f = fixture()

    -- Simulate a save operation that returns without writing the expected
    -- output file.
    f.kt.save_instrument = function() end

    lu.assertErrorMsgContains(
        "Failed to save",
        f.run
    )

    lu.assertEquals(f.removed, {1})
end

function TestMaker:test_partial_batch_failure()
    local f = fixture(build_sample_path_list(177))

    local save = f.kt.save_instrument

    f.kt.save_instrument = function(index, path, options)
        if index == 2 then
            error("Simulated save failure")
        end

        save(index, path, options)
    end

    lu.assertErrorMsgContains(
        "Completed 1 of 3 instruments",
        f.run
    )

    -- The first output should remain intact.
    lu.assertEquals(#f.saved, 1)
    lu.assertTrue(f.files["/Output/Kicks 01.nki"])

    -- Should not have attemptted to create the third instrument.
    lu.assertEquals(#f.instruments, 2)

    -- Both temporary instruments should have been removed.
    lu.assertEquals(f.removed, {1, 2})
end

function TestMaker:test_cleanup_failure()
    local f = fixture()

    f.kt.remove_instrument = function()
        error("Simulated removal failure")
    end

    lu.assertErrorMsgContains(
        "Instrument cleanup failed",
        f.run
    )
end

function TestMaker:test_preserve_original_error()
    local f = fixture()

    f.kt.add_zone = function()
        error("Original mapping failure")
    end

    f.kt.remove_instrument = function()
        error("Secondary cleanup failure")
    end

    lu.assertErrorMsgContains(
        "Original mapping failure",
        f.run
    )
end
