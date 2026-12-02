# 01 — Set up the MorningDAW session for a song

<!--
Template. Scripts/Open-SongInDaw.ps1 fills in every {{PLACEHOLDER}} from the song's track_meta.json
and copies the result to the clipboard. Paste it into Claude Code (with the morningdaw MCP server
connected) or into MorningDAW's Assistant (Ctrl+I). Do not paste this file with placeholders unfilled.
-->

You are setting up a MorningDAW project for a song using the `morningdaw` MCP tools. The song's values are below (taken from `{{TRACK_META_PATH}}`), so you do not need to open any file.

## Song

| Setting | Value |
|---|---|
| Song | {{SONG_SLUG}} |
| Tempo | {{BPM}} BPM |
| Key | {{KEY_ROOT}} {{SCALE}} |
| Time signature | {{TIME_SIGNATURE}} |
| Stem sample rate | {{SAMPLE_RATE}} Hz, 32-bit float WAV |
| Stem folder | {{EXPORT_DIR}} |

Stems (each starts at bar 1, sample 0):

{{STEM_LIST}}

{{VOICE_NOTE}}

## Rules

1. First list the MorningDAW tools you have. Use only those tools; never invent tool, instrument or effect names.
2. If a step below has no matching tool, do not improvise: add it to a "Do this by hand" list for the user at the end.
3. Make one change at a time and say what you changed. Every change must stay undoable.
4. If the tempo, key or time signature above is "unknown", ask the user for it before step 1.

## Tool map

These are the morningdaw tools this needs (checked against MorningDAW 1.7.92). Confirm each exists in your tool list before using it.

| Step | Tool |
|---|---|
| Read the project first | `get_project` |
| Tempo | `set_tempo` |
| Key and scale | `set_song` |
| Time signature | `set_time_signature` |
| Audio tracks | `add_track` (type audio), then `set_track` for the name |
| Group faders | `add_vca_group`, then `set_track` to assign tracks |
| Import stems | `import_audio` |
| Save | `save_version`, `save_project` |

There is no MCP tool for folder tracks, track output routing or the project sample rate.

## Steps

1. Read the project with `get_project`. If it already has tracks with the stem names below, stop and ask the user whether to start a new project instead. Leave any other existing tracks alone (a new project starts with empty `Instrument 1` and `Audio 1`); list the empty ones under "Do this by hand" as safe to delete.
2. Set the song title to `{{SONG_SLUG}}`, the key to {{KEY_ROOT}} with scale {{SCALE}} (`set_song`), the tempo to {{BPM}} BPM, and the time signature to {{TIME_SIGNATURE}} from bar 1.
3. Tell the user to check the project sample rate is {{SAMPLE_RATE}} Hz (Preferences → Audio); the stems are {{SAMPLE_RATE}} Hz and no tool can change it.
4. Create one audio track per stem, in this order, named exactly after the stem. Prefix each name with its group so the groups read clearly (e.g. `Vocals · 01_vocals_rvc`):
{{TRACK_PLAN}}
5. Create VCA groups `Vocals`, `Rhythm` and `Music`, and assign each track to its group's VCA. (`FX Sends` gets its tracks in prompt 02.)
6. Import each stem file from the stem folder onto its track at bar 1, beat 1 with `import_audio`. If a file cannot be imported, tell the user to drag it from the stem folder onto its track at bar 1.
7. Mute `02_vocals_orig` if the stem list marks it as a muted guide. Set any mono stem's track pan to centre.
8. Save a version named `01 session setup`, then save the project.

## Report back

- The tempo, key, scale and time signature you set.
- The tracks and groups you created, and which stems were imported.
- The "Do this by hand" list, if any.
- Next for the user: run MorningDAW's right-click **Convert → Melody to MIDI** on `04_bass` and **Convert → Rhythm to MIDI** on `03_drums`, then run prompt 02.
