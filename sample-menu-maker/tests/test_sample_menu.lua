local lu = require("luaunit")
local menu = require("sample_menu")


--------------------------------------------------------------------------------
-- Utilities to Generate Test Data
--------------------------------------------------------------------------------

local function build_sample_file_list(count)
    local samples = {}

    for i = 1, count do
        samples[i] = string.format("Sample %05d.wav", i)
    end

    return samples
end


--------------------------------------------------------------------------------
-- MIDI Note Names
--------------------------------------------------------------------------------

TestNoteNames = {}

function TestNoteNames:test_kontakt_octave_numbering()
    local cases = {
        [0]   = "C-2",
        [11]  = "B-2",
        [12]  = "C-1",
        [21]  = "A-1",
        [24]  = "C0",
        [35]  = "B0",
        [36]  = "C1",
        [37]  = "C#1",
        [48]  = "C2",
        [60]  = "C3",
        [107] = "B6",
        [108] = "C7",
        [127] = "G8",
    }

    for note, expected in pairs(cases) do
        lu.assertEquals(
            menu.note_name(note),
            expected,
            "MIDI note: " .. note
        )
    end
end

function TestNoteNames:test_all_pitch_classes()
    local expected = {
        "C1", "C#1", "D1", "D#1",
        "E1", "F1", "F#1", "G1",
        "G#1", "A1", "A#1", "B1",
    }

    for i, name in ipairs(expected) do
        lu.assertEquals(menu.note_name(35 + i), name)
    end
end


--------------------------------------------------------------------------------
-- Finder/Explorer-Like Filename Sorting
--------------------------------------------------------------------------------

TestFilenameSort = {}

function TestFilenameSort:test_numeric_order()
    local samples = {
        "Kick 10.wav",
        "Kick 1.wav",
        "Kick 100.wav",
        "Kick 2.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "Kick 1.wav",
        "Kick 2.wav",
        "Kick 10.wav",
        "Kick 100.wav",
    })
end

function TestFilenameSort:test_multiple_numeric_components()
    local samples = {
        "Kit 10 Kick 1.wav",
        "Kit 2 Kick 10.wav",
        "Kit 2 Kick 2.wav",
        "Kit 1 Kick 20.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "Kit 1 Kick 20.wav",
        "Kit 2 Kick 2.wav",
        "Kit 2 Kick 10.wav",
        "Kit 10 Kick 1.wav",
    })
end

function TestFilenameSort:test_case_insensitivity()
    local samples = {
        "kick 10.wav",
        "Kick 2.wav",
        "KICK 1.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "KICK 1.wav",
        "Kick 2.wav",
        "kick 10.wav",
    })
end

function TestFilenameSort:test_case_tie_breaker()
    local samples = {
        "kick.wav",
        "Kick.wav",
        "KICK.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "KICK.wav",
        "Kick.wav",
        "kick.wav",
    })
end

function TestFilenameSort:test_leading_zeros()
    local samples = {
        "Kick 10.wav",
        "Kick 2.wav",
        "Kick 002.wav",
        "Kick 02.wav",
        "Kick 001.wav",
        "Kick 00.wav",
        "Kick 0.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "Kick 0.wav",
        "Kick 00.wav",
        "Kick 001.wav",
        "Kick 002.wav",
        "Kick 02.wav",
        "Kick 2.wav",
        "Kick 10.wav",
    })
end

function TestFilenameSort:test_equal_numeric_runs()
    local samples = {
        "Kit 01 Kick 10.wav",
        "Kit 1 Kick 2.wav",
        "Kit 001 Kick 1.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "Kit 001 Kick 1.wav",
        "Kit 1 Kick 2.wav",
        "Kit 01 Kick 10.wav",
    })
end

function TestFilenameSort:test_large_numbers()
    lu.assertTrue(menu.compare_filenames(
        "Kick 99999999999999999999.wav",
        "Kick 100000000000000000000.wav"
    ))

    lu.assertFalse(menu.compare_filenames(
        "Kick 100000000000000000000.wav",
        "Kick 99999999999999999999.wav"
    ))
end

function TestFilenameSort:test_prefixes()
    lu.assertTrue(menu.compare_filenames("Kick", "Kick 1"))
    lu.assertFalse(menu.compare_filenames("Kick 1", "Kick"))

    lu.assertTrue(menu.compare_filenames("", "Kick"))
    lu.assertFalse(menu.compare_filenames("Kick", ""))
end

function TestFilenameSort:test_alphabetical_order()
    local samples = {
        "Snare.wav",
        "Kick.wav",
        "Clap.wav",
        "HiHat.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "Clap.wav",
        "HiHat.wav",
        "Kick.wav",
        "Snare.wav",
    })
end

function TestFilenameSort:test_punctuation_order()
    local samples = {
        "Kick#1.wav",
        "Kick.1.wav",
        "Kick-1.wav",
        "Kick_1.wav",
        "Kick 1.wav",
        "Kick(1).wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "Kick 1.wav",
        "Kick_1.wav",
        "Kick-1.wav",
        "Kick.1.wav",
        "Kick(1).wav",
        "Kick#1.wav",
    })
end

function TestFilenameSort:test_punctuation_and_digits()
    local samples = {
        "Kick2.wav",
        "Kick_10.wav",
        "KickA.wav",
        "Kick_2.wav",
        "Kick10.wav",
        "Kick#2.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "Kick_2.wav",
        "Kick_10.wav",
        "Kick#2.wav",
        "Kick2.wav",
        "Kick10.wav",
        "KickA.wav",
    })
end

function TestFilenameSort:test_musical_pitch_names()
    local samples = {
        "Bass_G#_120.wav",
        "Bass_C#_120.wav",
        "Bass_C_120.wav",
        "Bass_A#_120.wav",
        "Bass_A_120.wav",
        "Bass_B_120.wav",
        "Bass_G_120.wav",
    }

    table.sort(samples, menu.compare_filenames)

    lu.assertEquals(samples, {
        "Bass_A_120.wav",
        "Bass_A#_120.wav",
        "Bass_B_120.wav",
        "Bass_C_120.wav",
        "Bass_C#_120.wav",
        "Bass_G_120.wav",
        "Bass_G#_120.wav",
    })
end

function TestFilenameSort:test_comparator_consistency()
    local names = {
        "",
        "Kick",
        "Kick.wav",
        "Kick 0.wav",
        "Kick 00.wav",
        "Kick 1.wav",
        "Kick 01.wav",
        "kick 1.wav",
        "Kick 2.wav",
        "Kick 10.wav",
        "Kick 10 Layer 2.wav",
        "Kick 10 Layer 10.wav",
        "Kick A.wav",
        "Kick-1.wav",
        "Snare.wav",
    }

    local compare_filenames = menu.compare_filenames

    for _, a in ipairs(names) do
        -- Irreflexivity.
        lu.assertFalse(compare_filenames(a, a))

        for _, b in ipairs(names) do
            -- Asymmetry.
            if compare_filenames(a, b) then
                lu.assertFalse(compare_filenames(b, a))
            end

            -- Distinct strings have a deterministic order.
            if a ~= b then
                lu.assertTrue(compare_filenames(a, b) or compare_filenames(b, a))
            end

            -- Transitivity.
            for _, c in ipairs(names) do
                if compare_filenames(a, b) and compare_filenames(b, c) then
                    lu.assertTrue(
                        compare_filenames(a, c),
                        a .. " < " .. b .. " < " .. c
                    )
                end
            end
        end
    end
end


--------------------------------------------------------------------------------
-- Instrument Naming
--------------------------------------------------------------------------------

TestInstrumentNaming = {}

function TestInstrumentNaming:test_ordinary_names()
    local cases = {
        "Kicks",
        "Leviathan 3 - Kicks",
        "808 Drum Hits",
        "Drums & Percussion (2026)",
        "John's Samples",
        "FX [Vol. 2]",
    }

    for _, name in ipairs(cases) do
        lu.assertEquals(
            menu.instrument_base_name(name),
            name
        )
    end
end

function TestInstrumentNaming:test_illegal_characters()
    local illegal = {
        "<", ">", ":", '"', "/", "\\",
        "|", "?", "*", "\t", "\n", "\r", "\0",
    }

    for _, char in ipairs(illegal) do
        lu.assertEquals(
            menu.instrument_base_name("A" .. char .. "B"),
            "A_B"
        )
    end

    lu.assertEquals(
        menu.instrument_base_name('Kicks: "Hard"?'),
        "Kicks_ _Hard__"
    )
end

function TestInstrumentNaming:test_trailing_periods_and_spaces()
    local cases = {
        "Kicks.",
        "Kicks ",
        "Kicks... ",
        "Kicks . . ",
    }

    for _, name in ipairs(cases) do
        lu.assertEquals(
            menu.instrument_base_name(name),
            "Kicks"
        )
    end
end

function TestInstrumentNaming:test_empty_names_get_default()
    local cases = {
        "",
        ".",
        "..",
        "...",
        " ",
        "   ",
        ". . ",
    }

    for _, name in ipairs(cases) do
        lu.assertEquals(
            menu.instrument_base_name(name),
            "Sample Menu"
        )
    end
end

function TestInstrumentNaming:test_hidden_folders()
    local cases = {
        ".Samples",
        ".Kicks",
        ".CON",
    }

    for _, name in ipairs(cases) do
        lu.assertEquals(
            menu.instrument_base_name(name),
            name
        )
    end
end

function TestInstrumentNaming:test_unicode_names()
    local cases = {
        "Percusión",
        "Batterie électronique",
        "太鼓",
        "Drums 🥁",
        "Leviathan – Kicks",
    }

    for _, name in ipairs(cases) do
        lu.assertEquals(
            menu.instrument_base_name(name),
            name
        )
    end
end


--------------------------------------------------------------------------------
-- MIDI Note Mapping Plan
--------------------------------------------------------------------------------

TestMapping = {}

function TestMapping:test_boundary_conditions()
    -- Expected pairs: {first MIDI note, sample count}.
    local cases = {
        {0,   {}},
        {1,   {{36, 1}}},
        {72,  {{36, 72}}},
        {73,  {{36, 73}}},
        {74,  {{35, 74}}},
        {87,  {{22, 87}}},
        {88,  {{21, 88}}},
        {89,  {{21, 88}, {36, 1}}},
        {146, {{21, 88}, {36, 58}}},
        {161, {{21, 88}, {36, 73}}},
        {162, {{21, 88}, {35, 74}}},
        {175, {{21, 88}, {22, 87}}},
        {176, {{21, 88}, {21, 88}}},
        {177, {{21, 88}, {21, 88}, {36, 1}}},
        {245, {{21, 88}, {21, 88}, {36, 69}}},
        {264, {{21, 88}, {21, 88}, {21, 88}}},
    }

    for _, case in ipairs(cases) do
        local count, expected = case[1], case[2]

        local plan = menu.build_plan(
            build_sample_file_list(count), "Kicks"
        )

        local actual = {}

        for _, entry in ipairs(plan) do
            actual[#actual + 1] = {
                entry.first_note,
                #entry.samples,
            }
        end

        lu.assertEquals(
            actual,
            expected,
            "Sample count: " .. count
        )
    end
end

function TestMapping:test_mapping_invariants()
    for count = 1, 500 do
        local samples = build_sample_file_list(count)
        local plan = menu.build_plan(samples, "Kicks")

        local mapped_samples = {}
        local names = {}

        lu.assertEquals(
            #plan,
            math.ceil(count / 88)
        )

        for part, entry in ipairs(plan) do
            local size = #entry.samples
            local first = entry.first_note
            local last = first + size - 1

            lu.assertTrue(size >= 1 and size <= 88)
            lu.assertTrue(first >= 21 and first <= 36)
            lu.assertTrue(last <= 108)

            -- Lower the starting note only when necessary.
            if first < 36 then
                lu.assertEquals(last, 108)
            end

            -- Every part except the last must be full.
            if part < #plan then
                lu.assertEquals(size, 88)
            end

            -- Instrument names must be unique.
            lu.assertNil(names[entry.name])
            names[entry.name] = true

            for _, sample in ipairs(entry.samples) do
                mapped_samples[#mapped_samples + 1] = sample
            end
        end

        -- No missing, duplicated, or reordered samples.
        lu.assertEquals(mapped_samples, samples)
    end
end

function TestMapping:test_single_instrument_name()
    for _, count in ipairs({1, 73, 88}) do
        local plan = menu.build_plan(
            build_sample_file_list(count), "Kicks"
        )

        lu.assertEquals(#plan, 1)
        lu.assertEquals(plan[1].name, "Kicks")
    end
end

function TestMapping:test_split_instrument_names()
    local plan = menu.build_plan(
        build_sample_file_list(177), "Kicks"
    )

    lu.assertEquals(plan[1].name, "Kicks 01")
    lu.assertEquals(plan[2].name, "Kicks 02")
    lu.assertEquals(plan[3].name, "Kicks 03")
end

function TestMapping:test_numbering_width_boundary()
    local cases = {
        {99,  "Kicks 01",  "Kicks 99"},
        {100, "Kicks 001", "Kicks 100"},
    }

    for _, case in ipairs(cases) do
        local num_parts = case[1]

        local plan = menu.build_plan(
            build_sample_file_list(88 * num_parts), "Kicks"
        )

        lu.assertEquals(#plan, num_parts)
        lu.assertEquals(plan[1].name, case[2])
        lu.assertEquals(plan[num_parts].name, case[3])

        -- Lexical ordering must match instrument ordering.
        for i = 2, #plan do
            lu.assertTrue(
                plan[i - 1].name < plan[i].name
            )
        end
    end
end

function TestMapping:test_preserve_sample_paths()
    local samples = {
        "/Samples/Kick 1.wav",
        "/Samples/Percusión 2.wav",
        [[D:\Samples\Kick 3.wav]],
        [[\\Server\Samples\Kick 4.wav]],
    }

    local plan = menu.build_plan(samples, "Kicks")

    lu.assertEquals(plan[1].samples, samples)
end

function TestMapping:test_preserve_input_order()
    -- Sorting is the caller's responsibility.
    local samples = {
        "Kick 10.wav",
        "Kick 2.wav",
        "Kick 1.wav",
    }

    local plan = menu.build_plan(samples, "Kicks")

    lu.assertEquals(plan[1].samples, samples)
end

function TestMapping:test_does_not_modify_input()
    local samples = build_sample_file_list(100)
    local original = build_sample_file_list(100)

    local plan = menu.build_plan(samples, "Kicks")

    lu.assertEquals(samples, original)

    -- Output arrays must not alias the input array.
    plan[1].samples[1] = "Modified.wav"

    lu.assertEquals(samples, original)
end
