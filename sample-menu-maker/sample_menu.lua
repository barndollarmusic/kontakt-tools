-- Utilities related to mapping audio samples to MIDI notes.

local M = {}

-- Prefer to start on C two octaves below middle C (which Kontakt labels as C1;
-- SPN labels that C2). Limit mapped range to the standard 88-key piano
-- keyboard (and split into additional NKIs if there are more audio files).
M.PREFERRED_START_NOTE = 36
M.LOWEST_NOTE = 21
M.HIGHEST_NOTE = 108

local MAX_SAMPLES = M.HIGHEST_NOTE - M.LOWEST_NOTE + 1


--------------------------------------------------------------------------------
-- MIDI Note Names
--------------------------------------------------------------------------------

local PITCH_CLASSES = {
    "C", "C#", "D", "D#", "E", "F",
    "F#", "G", "G#", "A", "A#", "B",
}

function M.note_name(midi_note_num)
    return PITCH_CLASSES[midi_note_num % 12 + 1]
        .. tostring(math.floor(midi_note_num / 12) - 2)
end


--------------------------------------------------------------------------------
-- Finder/Explorer-Like Filename Sorting
--------------------------------------------------------------------------------

-- Approximate English Unicode collation for printable ASCII.
-- Inspired by Finder-style filename sorting.
local COLLATION_ORDER =
    [=[ _-,;:!?.'"()[]{}@*/\&#%`^+<=>|~$0123456789abcdefghijklmnopqrstuvwxyz]=]

local COLLATION_WEIGHTS = {}

for i = 1, #COLLATION_ORDER do
    COLLATION_WEIGHTS[COLLATION_ORDER:sub(i, i)] = i
end

local function collation_weight(char)
    return COLLATION_WEIGHTS[char]
        or (#COLLATION_ORDER + char:byte())
end

-- Compares filenames approximately like Finder and Explorer sort them
-- (case-insensitive, with special handling for corresponding runs of numeric
-- digits and English locale aware conventions for sorting special ASCII
-- characters in a Unicode collation sort of way); returns `true` if `a` should
-- sort before `b`.
function M.compare_filenames(a, b)
    local original_a, original_b = a, b
    a, b = a:lower(), b:lower()

    local i, j = 1, 1
    while i <= #a and j <= #b do
        local ac = a:sub(i, i)
        local bc = b:sub(j, j)

        if ac:match("%d") and bc:match("%d") then
            local ar = a:sub(i):match("^%d+")
            local br = b:sub(j):match("^%d+")

            local an = ar:gsub("^0+", "")
            local bn = br:gsub("^0+", "")

            if #an ~= #bn then
                return #an < #bn
            end

            if an ~= bn then
                return an < bn
            end

            i = i + #ar
            j = j + #br
        else
            if ac ~= bc then
                return collation_weight(ac)
                    < collation_weight(bc)
            end

            i = i + 1
            j = j + 1
        end
    end

    if i <= #a then return false end
    if j <= #b then return true end

    -- Deterministic tie-breaker.
    for k = 1, math.min(#original_a, #original_b) do
        local ab, bb = original_a:byte(k), original_b:byte(k)

        if ab ~= bb then
            return ab < bb
        end
    end

    return #original_a < #original_b
end


--------------------------------------------------------------------------------
-- Instrument Naming
--------------------------------------------------------------------------------

function M.instrument_base_name(folder_name)
    -- Sanitize special characters and handle whitespace.
    local name = folder_name:gsub('[<>:"/\\|?*%c]', "_")
    name = name:gsub("[%. ]+$", "")

    -- If there are no characters left, use a boring default.
    if name == "" then
        return "Sample Menu"
    end

    -- Handle special Windows reserved device names.
    local stem = (name:match("^[^%.]+") or ""):upper()
    stem = stem:gsub(" +$", "")

    return name
end


--------------------------------------------------------------------------------
-- MIDI Note Mapping Plan
--------------------------------------------------------------------------------

-- Builds a plan for mapping the given list of (already sorted) `samples` to
-- MIDI notes. Partitions them into multiple NKI instruments if necessary.
function M.build_plan(samples, base_name)
    local num_parts = math.ceil(#samples / MAX_SAMPLES)
    local suffix_width = math.max(2, #tostring(num_parts))
    local plan = {}

    for part = 1, num_parts do
        local first_index = (part - 1) * MAX_SAMPLES + 1
        local last_index = math.min(
            part * MAX_SAMPLES, #samples
        )

        local count = last_index - first_index + 1

        -- Start on preferred starting note, unless we would run out of room;
        -- in that case, start as low as necessary to end on the highest 88-key
        -- keyboard note.
        local first_note = math.min(
            M.PREFERRED_START_NOTE,
            M.HIGHEST_NOTE - count + 1
        )

        local name = base_name

        if num_parts > 1 then
            name = name .. " " .. string.format(
                "%0" .. suffix_width .. "d", part
            )
        end

        local entry = {
            name = name,
            first_note = first_note,
            samples = {},
        }

        for i = first_index, last_index do
            entry.samples[#entry.samples + 1] = samples[i]
        end

        plan[#plan + 1] = entry
    end

    return plan
end


return M
