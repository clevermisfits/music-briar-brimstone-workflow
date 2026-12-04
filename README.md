# music-briar-brimstone-workflow

The song pipeline for **Briar & Brimstone**: Dark Country, Southern Gothic and Appalachian Outlaw music on the Clever Misfits label. It is a local, Windows-native pipeline. You draft songs with ACE-Step in ComfyUI from genre presets and split the winning take into stems. Then you arrange and mix in MorningDAW through its MCP server, and package releases for Symphonic and a Faircamp catalog.

The toolset is copied from `music-speakeasy-workflow` and adapted for the genre. Both projects use the same ComfyUI install, models and MorningDAW, but keep separate workspaces. For now the lead vocal is ACE-Step's own generated singer. Your own RVC voice model can be dropped in later without changing the graphs.

Code, workflow JSON, style presets, prompts and lyrics are tracked here. Audio, model weights, vocal recordings and machine paths never are; they live in a gitignored `MediaRoot` and `studio.config.local.json`.

## Pipeline

1. **Graph A** – `Workflows/01_draft_acestep_api.json`: fast drafts with ACE-Step 1.5 (2B), with BPM, key and time signature locked. Genre presets and vocal personas live in `Styles/genre_presets.json`.
2. **Graph B** – `Workflows/02_finish_stems_rvc_api.json`: run only on the chosen draft. Mel-Band RoFormer vocal split and Hybrid Demucs 3-stem instrumental split, giving 32-bit float WAV stems (see [Docs/DECISIONS.md](Docs/DECISIONS.md)). The RVC voice swap runs only when a voice model is set; until then the ACE-Step vocal is the lead.
3. **MorningDAW** – grid lock, Rhythm-to-MIDI (drums), Melody-to-MIDI (bass/lead), Vocal Strip polish, then an MCP-driven mix tuned for acoustic roots music: real bass and drums lead, a chamber room and a country slapback instead of plate and ping-pong.
4. **Release & Distribution** – `Scripts/New-ReleasePackage.ps1` and `Scripts/Build-FaircampSite.ps1`: loudness and true-peak check, a 24-bit metadata-stripped master and `3000x3000` JPEG cover for Symphonic, and an owned ISRC ledger. They also write an ASCAP/MLC/SoundExchange CSV and a U.S. Copyright Office proof bundle that states honestly whose voice and words were used. A static Faircamp catalog serves `clevermisfits.com/briar-brimstone/` on GitHub Pages (see [Docs/DISTRIBUTION_RUNBOOK.md](Docs/DISTRIBUTION_RUNBOOK.md)).

The graphs are kept separate so each fits in 8 GB of VRAM.

## Genre presets

`pwsh -File Scripts/New-SongDraft.ps1 -ListPresets` prints them. Each sets a prose style caption, a vocal persona, default tempo, key and time signature, and the singing rate used to size the draft's length from the lyric; anything you pass explicitly wins, and `-Style` adds song-specific detail. `-PlanOnly` prints the caption, length estimate and lyric warnings without drafting.

| Preset | Sound | Defaults | Persona |
|---|---|---|---|
| `dark-country` | Slow-burn outlaw country ballad with a Southern rock edge: tremolo guitar, resonator slide, pedal steel | 76 BPM, E minor, 4/4 | male-baritone |
| `outlaw-blues-rock` | Gritty Southern blues rock with an outlaw edge: overdriven slide, bluesy lead solos, heavy stomping drums | 72 BPM, E minor, 4/4 | male-growl |
| `southern-gothic` | Americana noir: pump organ, bowed bass, slide resonator, stomps | 68 BPM, D minor, 6/8 | female-alto |
| `appalachian-outlaw` | Driving old-time string band: clawhammer banjo, fiddle, stomp and clap | 128 BPM, A minor, 4/4 | male-baritone |
| `murder-ballad` | Traditional modal folk waltz, voice and fingerpicked guitar with a fiddle drone | 88 BPM, D minor, 3/4 | female-alto |
| `brimstone-gospel` | Dark revival gospel: stomps, claps, pump organ, call-and-response | 96 BPM, C minor, 4/4 | duet |

Personas: `male-baritone` (gravelly, weathered), `male-growl` (very deep, raspy gravel growl), `female-alto` (haunting, smoky), `duet` (trading verses, high-lonesome harmony). Why the captions are written this way: `reports/ACE Step music quality practices.md`.

## Repository layout

| Path | Contents |
|---|---|
| `Workflows/` | ComfyUI API-format workflows and `node_schemas.json` captured from `/object_info` |
| `Styles/` | `genre_presets.json`: genre presets and vocal personas for Graph A |
| `Scripts/` | PowerShell automation (setup, checks, ComfyUI API calls, file routing, release) |
| `DawPrompts/` | Reusable MorningDAW MCP prompts for session setup and the genre mix chain |
| `Docs/` | Runbooks and architecture notes |
| `Lyrics/` | Song lyric and structure text files (provenance in `Lyrics/README.md`) |
| `Research/` | Weekly song-opportunity reports and the research skip list |
| `.claude/skills/song-opportunity-research/` | Skill: weekly song research (YouTube Music direct + X/Bluesky social pulse by default, 0 credits; optional vidIQ follow-up when asked) |
| `studio.config.example.json` | Template for the local config (no personal paths) |
| `CLAUDE.md` | Project rules for Claude Code sessions |

Gitignored, local only:

| Path | Contents |
|---|---|
| `studio.config.local.json` | This machine's paths |
| `workspace/` (default `MediaRoot`) | `VoiceModels/`, `RawVocals/`, `Drafts/`, `ComfyExports/`, `MorningDAW_Projects/`, `Releases/`, `FaircampCatalog/`, `FaircampBuild/` |

## Prerequisites

- Windows 11 with an NVIDIA GPU (8 GB VRAM or more) and a current driver
- PowerShell 7 (`pwsh`)
- [ComfyUI](https://www.comfy.org/) (Desktop or portable), reachable at `http://127.0.0.1:8188`, with the audio stack from `Scripts/Install-ComfyAudioStack.ps1` (already installed if the speakeasy project runs on this machine)
- `git` and `ffmpeg` on `PATH`
- MorningDAW, plus its MCP server registered with the `claude` CLI
- Claude Code CLI (`claude`) installed natively on Windows
- Optional: Applio, for training your own RVC voice model later

## Setup

1. Copy the config template and fill in your paths (on a machine that already runs the speakeasy project, the ComfyUI, RVC and MorningDAW paths are the same):

   ```powershell
   Copy-Item studio.config.example.json studio.config.local.json
   ```

   Relative paths (such as the default `workspace`) resolve against the repo root. Environment variables such as `%LOCALAPPDATA%` are expanded. Keep `DefaultVoiceModel` empty until your own voice is deployed. All Clever Misfits projects mint ISRCs under one registrant code, so `IsrcLedgerPath` must point at the one shared ledger file. `New-ReleasePackage.ps1` refuses to mint an ISRC while it is empty.

2. Create the media folders under `MediaRoot`: `VoiceModels`, `RawVocals`, `Drafts`, `ComfyExports`, `MorningDAW_Projects`.

3. Check the environment:

   ```powershell
   pwsh -File Scripts/Test-StudioEnv.ps1
   ```

4. If the audio nodes are not installed yet, install them and restart ComfyUI:

   ```powershell
   pwsh -File Scripts/Install-ComfyAudioStack.ps1
   ```

## Vocals: existing voices now, your voice later

- **Now:** each preset's persona tells ACE-Step what singer to generate. `Export-SongStems.ps1` keeps that vocal (no RVC), and `02_vocals_orig` is the lead in MorningDAW. Release paperwork discloses it as an AI-generated vocal.
- **Later:** record the takes in [Docs/VOICE_RECORDING_GUIDE.md](Docs/VOICE_RECORDING_GUIDE.md) (it has a section on extra material for this genre), train with [Docs/APPLIO_8GB_RUNBOOK.md](Docs/APPLIO_8GB_RUNBOOK.md), deploy with `Scripts/Deploy-VoiceModel.ps1`, then set `DefaultVoiceModel` in `studio.config.local.json`. Every export then swaps in your voice.
- **Duets:** a duet's vocal stem holds both singers. Do not RVC-convert it; keep the ACE-Step vocal (`-SkipRvc`).

## Scripts

| Script | Purpose |
|---|---|
| `Scripts/Test-StudioEnv.ps1` | Checks config paths, required tools, ComfyUI's Python and CUDA, the ComfyUI API, and the `.gitignore` guardrails. Exits non-zero if a required check fails. `-SkipApi` skips the ComfyUI API check. |
| `Scripts/Install-ComfyAudioStack.ps1` | Installs the ACE-Step, Mel-Band RoFormer, Hybrid Demucs, TTS-Audio-Suite (RVC) and ComfyUI-HQ-Audio (32-bit float WAV save, pinned commit) nodes into ComfyUI with ComfyUI's own Python, keeping torch/torchaudio/torchvision/numpy pinned. Safe to re-run; `-Update` pulls unpinned packs. |
| `Scripts/Start-ComfyHeadless.ps1` | Starts ComfyUI without a window, waits for the API and reports custom-node import failures. `-Port 8189` runs it alongside Comfy Desktop; `-Stop` shuts it down. |
| `Scripts/New-SongDraft.ps1` | Graph A: generates `-Variations` ACE-Step 1.5 drafts (distinct seeds) from a `-Preset` and/or `-Persona` (or a free `-Style`), a lyrics file, BPM, key, time signature and duration. Saves 32-bit float WAVs and `draft_meta.json` (with the preset and persona) to `MediaRoot/Drafts/<date-slug>/`. `-ListPresets` prints the presets. |
| `Scripts/Export-SongStems.ps1` | Graph B: uploads the chosen draft, splits vocals (Mel-Band RoFormer) and drums/bass/other (Hybrid Demucs). With a voice model (`-VoiceModel` or `DefaultVoiceModel`) it also converts the vocal with RVC; without one it keeps the ACE-Step vocal. Moves the stems plus `track_meta.json` to `ComfyExportsDir/<date-slug>/`. |
| `Scripts/Test-VocalLyrics.ps1` | Whisper lyric audit: transcribes the lead vocal stem of the newest export (or `-ExportDir`) with the video engine's Whisper auditor (`VideoEngineRoot`), aligns it with the draft's lyrics, and marks each line `ok`, `partial` (listen) or `MISSING`. Writes `vocal_audit.json` next to the stems. Whisper hears singing (and drawled singing especially) less reliably than speech. |
| `Scripts/Register-MorningDawMcp.ps1` | Registers MorningDAW's built-in MCP server with Claude Code at user scope, reading the port and token from MorningDAW's settings without printing the token. Run it yourself; see [Docs/MORNINGDAW_MCP_SETUP.md](Docs/MORNINGDAW_MCP_SETUP.md). Already done if the speakeasy project uses it. |
| `Scripts/Open-SongInDaw.ps1` | For the newest stem export (or `-ExportDir`): prints a MorningDAW checklist with the song's BPM, key and time signature, opens the folder, and copies the filled-in `DawPrompts/01_init_session.md` (or `-Step 2`: `02_hybrid_mix_chain.md`, with stem peaks and the slapback time) to the clipboard. |
| `Scripts/Prep-VocalDataset.ps1` | Copies raw vocal takes into a clean RVC training set (40 kHz, 16-bit mono WAV, 80 Hz high-pass, silence trimmed, peak -1 dB) and prints total minutes. `-HoldoutClip` keeps one take out as `RawVocals/test_clip.wav`. |
| `Scripts/Deploy-VoiceModel.ps1` | Copies a trained `.pth` + `.index` as `<ModelName>.pth/.index` into `MediaRoot/VoiceModels/<ModelName>/` and `RvcModelsDir`, after checking git ignores every in-repo destination. Shows in ComfyUI as `local:<ModelName>.pth`. |
| `Scripts/New-ReleasePackage.ps1` | Stage 4: checks master loudness and true peak, writes a Symphonic-compliant 24-bit metadata-stripped WAV and `3000x3000` JPEG cover, and mints or reuses an ISRC from the shared Clever Misfits ledger (`IsrcLedgerPath`; refuses to mint while it is empty). It also writes `symphonic_submission.md`, `royalty_registrations.csv` and `human_authorship_proof.json`, whose provenance follows the real vocal source and `-LyricsSource Original/Traditional`. Optionally stages Faircamp (`-StageFaircamp`) and a YouTube visualizer (`-RenderVisualizer`). Defaults: artist Briar & Brimstone, label Clever Misfits, genre Country. |
| `Scripts/Build-FaircampSite.ps1` | Previews (`-Preview`) or builds the Faircamp static catalog from `FaircampCatalog/`, checks GitHub Pages size caps, and optionally mirrors to `FaircampDeployDir` (`-SyncDeployDir`). |
| `Scripts/Export-NodeSchemas.ps1` | Writes `Workflows/node_schemas.json` from `/object_info` for the pipeline's nodes, with local file names stripped from dropdowns. |
| `Scripts/Test-Workflows.ps1` | Offline checks of `Workflows/*_api.json` against `node_schemas.json`, of `Styles/genre_presets.json` (keys, time signatures, tempos, personas), plus a scan for personal paths in workflows, scripts and docs. |
| `Scripts/StudioCommon.psm1` | Shared config and ComfyUI API helpers imported by the other scripts. |

### Making a song

```powershell
pwsh -File Scripts/New-SongDraft.ps1 -Title 'Where the Briar Grows' -Preset southern-gothic -Persona duet -LyricsPath where_the_briar_grows.txt
```

```powershell
pwsh -File Scripts/New-SongDraft.ps1 -Title 'Pretty Polly' -Preset murder-ballad -LyricsPath pretty_polly_traditional.txt
```

Pick the best take, then split it (no voice model set, so the ACE-Step vocal stays):

```powershell
pwsh -File Scripts/Export-SongStems.ps1 -InputWav <MediaRoot>\Drafts\<date>-pretty-polly\take_02_seed<seed>.wav
```

Check that every lyric line was sung before taking the song to the DAW (long lyrics in a short `-Duration` get rushed or dropped):

```powershell
pwsh -File Scripts/Test-VocalLyrics.ps1
```

```powershell
pwsh -File Scripts/Open-SongInDaw.ps1
```

ACE-Step 1.5 accepts 2, 3, 4 or 6 beats per bar (`-TimeSignature 4/4`, `3/4`, `6/8`, `2/4`). Waltz time (3/4) and 6/8 suit ballads and Southern Gothic. Keys are given like `Am`, `F#m`, `Bb` or `E major`.
