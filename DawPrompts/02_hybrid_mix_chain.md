# 02 — Hybrid mix chain

<!--
Template. Scripts/Open-SongInDaw.ps1 -Step 2 fills in every {{PLACEHOLDER}} (including measured stem
peaks) and copies the result to the clipboard. Run it after prompt 01, once the stems are on their
tracks at bar 1 and the user has run Convert → Melody to MIDI on 04_bass and Convert → Rhythm to MIDI
on 03_drums. Device parameters below were read live from MorningDAW on 2026-11-27.
-->

You are building a first mix for the song **{{SONG_SLUG}}** ({{BPM}} BPM, {{KEY_ROOT}} {{SCALE}}, {{TIME_SIGNATURE}}) with the `morningdaw` MCP tools. The project was set up by prompt 01, so each stem track is named `<Group> · <stem>` (e.g. `Rhythm · 04_bass`) and follows a `Vocals`, `Rhythm` or `Music` VCA. The lead vocal track is **{{LEAD_VOCAL}}**.

Style of the song: *{{STYLE}}*

{{VOICE_NOTE}}

## Rules

1. First list the morningdaw tools you have, then read the project with `get_project` and the installed devices with `list_plugins`. Use only tools and device names that exist; never invent one.
2. After adding any device, read it with `get_device` and set parameters only by the names it shows. If a parameter's meaning is not clear from its name or choice list (for example a bare numeric `type` with no choices), do not guess: remove the device and put the step on the "Do this by hand" list with the exact setting to use.
3. Make one change at a time and say what you changed. Keep every change undoable.
4. Track indexes shift when tracks are added (VCA and FX tracks are inserted, not always appended). Re-read `get_project` before any step that uses an index you got earlier.
5. Before step 1, check with `get_project` that the conversion tracks exist: `04_bass Melody` (an Ember track from **Convert → Melody to MIDI**) and `03_drums Drums` (a Drum Machine track from **Convert → Rhythm to MIDI**). If either is missing, stop and ask the user to run the conversion. Note that the conversions **mute** the source audio tracks `Rhythm · 04_bass` and `Rhythm · 03_drums`, and Rhythm to MIDI also mutes the `03_drums` audio **clip** itself (check with `list_clips`; unmuting the track alone leaves it silent).

## What the tools can and cannot do

Checked live on 2026-11-27.

| Job | Tools | Devices and the parameters that matter |
|---|---|---|
| Inspect | `get_project`, `list_devices`, `get_device`, `list_plugins` | |
| Input trim | `add_device`, `set_device` | `Gainer`: `gain` in dB |
| Levels, pan, mute, VCA | `set_track` | |
| Clip mute | `list_clips`, `edit_clip` (action `unmute`) | |
| Compression | `add_device`, `set_device` | `Compressor`: `threshold` dB, `ratio`, `attack` ms, `release` ms, `makeup` dB. **No sidechain input.** |
| Level riding | | `Rider`: `target` dB (-40..-6), `range` dB, `speed` 0..1 |
| De-essing | | `Hush` is a **de-esser**, not noise reduction: `freq` Hz, `thresh` dB, `range` dB, `mode` Split/Wide |
| FX returns | `add_fx_track` (kind `reverb` or `delay`), `set_send`, `set_track` (name) | `kind: reverb` gives a `Convolution Reverb`: `type` (Room, Chamber, Plate, Hall, ...), `decay` 0.25..1.5, `predelay` ms, `low` (built-in low cut, Hz). `kind: delay` gives a `Delay`: `time` ms, `feedback` 0..1, `ping-pong`, `tone` |
| Chords | `detect_chords`, `get_chords` | |
| Save | `save_version`, `save_project` | |

Not available over MCP:

- the **Master** track (it does not appear in `get_project`), so no master chain or loudness metering;
- the **instrument device** on a track (`list_devices` lists effects only), so a synth's sound cannot be changed;
- track output routing to a bus, sidechain routing, MorningDAW's Vocal Strip, and Melody/Rhythm to MIDI;
- a usable high-pass: `Analog Filter` has a bare numeric `type`, and `EQ` bands do not show their shape.

A track follows only **one** VCA, so do not create new VCA groups for tracks that already follow one.

## Stem peaks

Measured from the stem files by `Open-SongInDaw.ps1` (the stems are 32-bit float and can peak above 0 dBFS):

{{STEM_PEAKS}}

## Steps

1. **Gain staging.** Add a `Gainer` as the first device on each stem audio track and set its `gain` to the value listed under Stem peaks, so each track peaks at about -6 dBFS before any other device. Leave the faders at 0 dB.
2. **Bass and drums: audio or MIDI?** Briar & Brimstone is acoustic roots music (dark country, Southern Gothic, Appalachian string band, murder ballads, revival gospel), so the **acoustic option is the default**:
   - **Acoustic (default):** the real recordings carry the sound. Unmute `Rhythm · 04_bass` and `Rhythm · 03_drums`. Mute `03_drums Drums`. Keep `04_bass Melody` muted, or at most a very quiet layer at about -18 dB: a synth bass under an upright or bowed bass sounds wrong in this genre.
   - **Electronic layer (only if the style above names electronic, trap, industrial or synth elements):** keep `03_drums Drums` and `04_bass Melody` at 0 dB, unmute the two audio tracks, and set them about 6 dB lower as a layer underneath.
   - **No-drum styles** (murder ballad, "no drums" in the style): `03_drums` mostly holds guitar or banjo attack and foot taps that leaked into the drum split. Keep `Rhythm · 03_drums` unmuted but about 6 dB lower, and keep `03_drums Drums` muted.
   - Whenever an audio track should play, also run `list_clips` and unmute any muted audio clip on it with `edit_clip`.
   - If unsure, choose the acoustic option and say so in the report.
   - Either way, assign `04_bass Melody` and `03_drums Drums` to the `Rhythm` VCA with `set_track` (`vca_group`).
   - The bass synth's sound cannot be set over MCP; if it should change (e.g. to a sine or triangle sub with a short release), put that on the "Do this by hand" list. Put "sidechain the bass to the kick" there too if the style calls for it (electronic styles); there is no sidechain over MCP.
3. **Chords (reference only).** Run `detect_chords` on `04_bass Melody` and check the result with `get_chords`. A single bass line gives rough chords (often many sus chords). Leave them in the chord track for the user to review; do not build a pad or other new instrument part from them.
4. **Lead vocal.** On **{{LEAD_VOCAL}}**, after the `Gainer`, add in this order:
   - `Compressor`: `ratio` 3, `threshold` about -24 dB (3-5 dB of gain reduction on a vocal peaking at -6 dBFS), `attack` 10, `release` 100, `makeup` 2;
   - `Rider`: `target` about -22, `range` 6, `speed` 0.5;
   - `Hush` as the de-esser: `freq` 6500 for a male baritone or 7500 for a female alto, `thresh` about -32, `range` 6, `mode` Split. For a duet in one stem, use 7000.
   Do not add a `Gate`: separated vocal stems have no room noise, and a gate cuts off breaths and soft endings. Keep the vocal centred. The genre wants the voice raw and close: do not push the compressor past about 5 dB of reduction, and leave grit and breath in. Add "if you prefer, replace this chain with Vocal Strip" to the "Do this by hand" list.{{GUIDE_VOCAL_STEP}}
5. **FX returns.** Create two FX tracks with `add_fx_track`, then re-read `get_project` for their indexes and name them `FX · Room` and `FX · Slapback`.
   - Room (kind `reverb`): `type` Chamber (or Room if Chamber is not offered), `decay` 0.6, `predelay` 15, `low` 200 (its built-in low cut, so no extra EQ). A wooden-room or church-chamber sound suits the genre; avoid Plate and Hall.
   - Slapback (kind `delay`): `time` {{SLAPBACK_MS}} (a classic country slapback), `feedback` 0.05 (a single repeat), `ping-pong` 0, `tone` 0.35 (darker repeat).
   - Send **{{LEAD_VOCAL}}** to the room at -16 dB and to the slapback at -20 dB with `set_send`. Also send `Music · 05_other` to the room at -20 dB so the fiddle, banjo, dobro and organ share the vocal's space.
   - Put "for a long, haunted tail on one line or the last word, add a 1/4-note delay throw ({{DELAY_MS}} is a 1/8 note at {{BPM}} BPM; double it) automated in by hand" on the "Do this by hand" list.
6. **Do this by hand: other instruments.** Put these on the list:
   - high-pass `05_other` at about 70-90 Hz (keep it low: pump organ, bowed bass and resonator body live down there);
   - if a banjo or fiddle is harsh, a gentle 2-3 dB dip around 2.5-3.5 kHz on `05_other`;
   - if pedal steel or fiddle masks the vocal in the verses, ride `05_other` down 2-3 dB under the vocal lines.
7. **Do this by hand: master.** Put this on the list: on the Master, add `EQ (Linear)` (flat, or a gentle cut below 30 Hz), then `Limiter` with its ceiling at -1.0 dB, then `Meter`; play the song through and adjust the limiter input for about -14 LUFS integrated with true peak at or below -1.0 dBTP.
8. Save a version named `02 mix chain`, then save the project.

## Report back

- Every device you added, with its main settings, per track, and which bass/drum option you chose in step 2 and why.
- The sends you created.
- The detected chord progression, flagged as rough.
- The "Do this by hand" list.
