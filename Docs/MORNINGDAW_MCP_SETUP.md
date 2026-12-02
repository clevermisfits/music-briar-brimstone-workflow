# MorningDAW MCP setup

MorningDAW has a built-in MCP server named `morningdaw`. Once it is registered, Claude Code can read and edit the open project with MorningDAW's song tools (tracks, clips, notes, device chains, instruments, FX tracks and sends, chord track, key/scale/tempo/time signature, markers, audio and MIDI import, saving). Every change is one undo step.

MorningDAW's built-in Assistant (**Window → Assistant**, `Ctrl + I`) uses the same tools. It runs on the Claude Code installed on this computer and its existing login, so it needs no separate key. If it says Claude Code isn't signed in, its **Sign in** button runs `claude auth login`.

Checked against MorningDAW 1.7.92 on Windows 11. MorningDAW 1.8.0 (build 3632743) was installed on 2026-11-27 after these checks; after restarting into 1.8.0, re-run `claude mcp list` and ask a new session to list the morningdaw tools, in case the tool set changed. The online manual (1.8) does not document the setup below; it comes from the app's own MCP page text.

## How it connects

| | |
|---|---|
| Transport | HTTP (streamable), `127.0.0.1` only |
| Address | `http://127.0.0.1:<port>/mcp` (default port `7311`) |
| Authentication | Header `Authorization: Bearer <token>` |
| Port | Preferences → MCP |
| Token | Shown on the MCP page. **New token** disconnects every client registered with the old one. |
| Allow edits | On: clients can change the project. Off: read-only. The DawPrompts need it on. |

## Point MorningDAW at the workspace (once)

MorningDAW saves projects to `Documents\MorningDaw\Projects` unless told otherwise, and on this machine Documents is synced to OneDrive. To keep projects, their copied stems and exported mixes in the gitignored workspace:

1. **Preferences → Behaviour → Projects folder** → Browse... → `<MediaRoot>\MorningDAW_Projects`. Save As and Open start here.
2. **Preferences → Behaviour → Export folder** → Browse... → the same folder. File → Export audio opens here (the folder last exported to still wins afterwards).

MorningDAW stores these as `pref_projects_dir.txt` and `pref_export_dir.txt` in `%APPDATA%\Morningdew Media\Morningdew MorningDAW\Settings`; `Scripts/Test-StudioEnv.ps1` warns if either points elsewhere. A project saved somewhere else can be moved with the app closed: it finds its audio through relative `Audio/...` paths.

## Turn the server on

1. Open MorningDAW.
2. In the Browser (right-hand panel), click the **plug** button in the row of small buttons along its bottom edge (next to Project, Markers & Regions, MIDI Event List and MIDI Mappings). This opens the **MCP** page.
3. Switch on **Enable MCP server**. Leave **Allow edits** on.

## Register it with Claude Code

Run this yourself in a terminal from the repo root:

```powershell
pwsh -File Scripts/Register-MorningDawMcp.ps1
```

It reads the port and token from MorningDAW's settings folder (`%APPDATA%\Morningdew Media\Morningdew MorningDAW\Settings`), removes any existing `morningdaw` registration, and runs the equivalent of:

```powershell
claude mcp add --scope user --transport http morningdaw http://127.0.0.1:7311/mcp --header "Authorization: Bearer <token>"
```

- `--scope user` makes it available in every Claude Code session on this computer. Without it, `claude mcp add` only registers the server for the current folder.
- `--header` comes last because it accepts several values.
- The token is never printed; `-WhatIf` shows the command with it masked.
- The MCP page's **Copy command** button gives the same command (with the token); add `--scope user` if you use it instead.

Re-run the script after **New token** or a port change.

## Check it

1. With MorningDAW open and the server on:

   ```powershell
   claude mcp list
   ```

   `morningdaw` should show as connected.
2. Start a **new** Claude Code session (servers load when a session starts) and ask for something read-only, such as the project's tempo and track list.

Verified 2026-11-27: `claude mcp list` showed `morningdaw` connected, a request without the token was refused (`401`, `WWW-Authenticate: Bearer`), and a fresh session read the open project with `get_project`.

## What the tools can and cannot do

MorningDAW 1.7.92 exposes 49 tools as `mcp__morningdaw__<name>`.

- **Read-only:** `get_project`, `get_selection`, `get_notes`, `get_chords`, `get_automation`, `get_device`, `list_clips`, `list_devices`, `list_plugins`, `list_chord_options`, `list_versions`.
- **Edits:** tracks (`add_track`, `add_fx_track`, `add_vca_group`, `duplicate_track`, `move_track`, `delete_track`, `set_track`, `set_send`, `set_automation`), devices (`set_instrument`, `add_device`, `set_device`, `remove_device`), clips and notes (`add_clip`, `edit_clip`, `add_notes`, `edit_notes`, `delete_notes`, `import_audio`, `import_midi`), chords (`set_chords`, `generate_chords`, `detect_chords`, `chords_to_notes`, `transpose_chords`, `delete_chords`, `write_melody`), song (`set_song`, `set_tempo`, `set_time_signature`, `add_marker`, `edit_marker`), and `undo`, `redo`, `save_version`, `save_project`, `set_options`, `transport`.
- **Not available:** folder/group tracks (VCA groups are), routing a track's output to a bus, the project sample rate, Melody/Rhythm to MIDI, and MorningDAW's Vocal Strip.

Built-in instruments include `Wyvern` and `Ember`. Built-in effects include `EQ (Linear)`, `Limiter`, `Maximizer`, `Meter`, `Compressor`, `Gate`, `Hush`, `Rider`, `Gainer`, `Reverb`, `Delay`, `Chorus` and `Analog Filter`. There is no device named Vocal Strip or de-esser, and features such as a compressor sidechain, a true-peak limiter or a LUFS readout only show in a device's parameters (`get_device`). The DawPrompts check these and list anything missing as a manual step.

## Use it

```powershell
pwsh -File Scripts/Open-SongInDaw.ps1
```

This copies the filled-in `DawPrompts/01_init_session.md` to the clipboard for the newest stem export; `-Step 2` copies the mix-chain prompt. Paste either into Claude Code or the Assistant.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `morningdaw` shows as failed in `claude mcp list` | MorningDAW is closed or **Enable MCP server** is off. Open it and turn the server on. |
| `missing or wrong token` | The token changed (**New token**). Re-run `Register-MorningDawMcp.ps1`. |
| Changes are refused ("the MCP panel allows reading only") | **Allow edits** is off on the MCP page. |
| Connection refused on the port | The port changed in Preferences → MCP, or another program uses it. Re-run the script after fixing the port. |
| Tools missing in an already-open Claude Code session | Start a new session after registering. |
| `Failed to authenticate: OAuth session expired` (Claude Code in a terminal, or the Assistant) | The Claude Code login expired. Run `claude auth login` and finish in the browser, or use the Assistant's **Sign in** button. |
| `Failed to connect — ConnectionRefused` | MorningDAW is closed or **Enable MCP server** is off; nothing is listening on the port. |
