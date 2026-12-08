# Sample Menu Maker

A **Kontakt Full 7.6+** automated tool for quickly generating “sample menu” NKI instruments out of
folders of WAV or AIFF audio files (with each sample mapped to a separate MIDI note).

Adds a few default conveniences like support for quickly identifying the audio file that corresponds
to the last sample you played, waveform visualization, ability to adjust pitch (coarse/fine,
including MIDI CC automation), and GUI controls for common parameters like attack, release, and
velocity sensitivity.

![Overview screenshots of Sample Menu Maker](../images/k8_sample_menu_maker_overview.png)

## Prerequisites

* Requires **Kontakt Full 7.6** or higher.
* This tool does NOT work with the free Kontakt Player.
* In Kontakt Options (under the main Kontakt menu in Kontakt 8+; it has moved around in previous
  versions), turn on **Developer > Enable developer features**.
* Download the
  [latest Sample Menu Maker release](https://github.com/barndollarmusic/kontakt-tools/releases/latest/download/sample-menu-maker.zip).
* Extract that downloaded ZIP file somewhere you can find on your computer.

## How to Make Sample Menu NKI Instruments

1. Use the main Kontakt dropdown menu (for Kontakt 8+) or File menu or Load/Save disk menu (for
   older Kontakt 7 versions) to select **Run Lua script...**.
2. Select `maker.lua` from your extracted `sample-menu-maker` folder.
3. Select the source folder containing your audio file samples.
4. Select the folder in which you want to save the generated Kontakt NKI instrument(s). This can be
   the same as the source folder if you want.
5. Open the generated NKI instrument(s) in Kontakt; optionally rename and resave if the default
   instrument names aren‘t clear enough.

## Sample Mapping

* Samples are sorted approximately like Finder and Explorer sort files in English locales.
* Samples are mapped chromatically, by default starting at MIDI note 36 (which Kontakt labels C1)
  two octaves below middle C.
* If there are between 74 and 88 audio sample files, that starting note will be lowered so that
  everything fits within the standard 88-key piano range.
* If there are 89 or more audio files in the source sample directory, this Lua script will split
  them up into 2+ NKI instruments.
* The generated Kontakt instrument(s) reference the sample audio files by absolute paths (so if you
  move those source samples, they will stop working).
* This script will not overwrite an existing NKI file, so if you need to regenerate instruments,
  delete or rename the previous `.nki` files first.

## MIDI CCs for Coarse and Fine Pitch

* These controls only affect sample playback speed when set before a note is played (*i.e.* you
  can’t use them for realtime automation during note playback).
* **Coarse Pitch (CC20)**: +/- 24 semitones; value `64` means unchanged; `40` is -24 semitones and
  `88` is +24 semitones.
* **Fine Pitch (CC21)**: +/- 50 cents; value `64` means unchanged; `14` means -50 cents and `114`
  means +50 cents.
* Any CC values outside of those ranges are clamped to the minimum and maximum pitch deviations.

## For Developers: Testing Code Changes

If you make any updates to the Lua script code, there are unit tests that use the
[LuaUnit](https://github.com/bluebird75/luaunit) test framework. See its documentation for
installation steps; typically you install it via [LuaRocks](https://luarocks.org).

```bash
# Run from this `sample-menu-maker/` directory.
lua tests/run_all_tests.lua
```
