# Project: Briar & Brimstone Music Workflow (ComfyUI + YuE2 vocals / custom RVC + MorningDAW)

Briar & Brimstone is a Dark Country, Southern Gothic and Appalachian Outlaw music project on the Clever Misfits label. This repo is a copy of the `music-speakeasy-workflow` toolset, adapted for the genre. The two repos share the same ComfyUI install, models, RVC folder and MorningDAW, but each has its own `workspace/` and ComfyUI output subfolder (`music-briar-brimstone/`).

## Repository & Environment
- Git Repo Root: `C:\Users\larry\Projects\clevermisfits\github\music-briar-brimstone-workflow`
- Sibling project: `C:\Users\larry\Projects\clevermisfits\github\music-speakeasy-workflow` (the source of this toolset). Fixes to shared scripts may belong in both repos; say so when you make one.
- OS: Windows 11 (native Windows terminal, NOT WSL2, so MorningDAW and CUDA share the same runtime and filesystem).
- Scripting Language: Use PowerShell (`.ps1`) for ALL setup, orchestration, file routing, and ComfyUI API scripts. Do NOT write custom Python wrapper scripts—only invoke ComfyUI's own embedded/venv Python when installing custom node `requirements.txt`.
- GPU Budget: 8GB NVIDIA VRAM. Never install or configure 4B XL checkpoints or combine song generation, stem separation, and RVC into a single monolithic graph.

## Git & Privacy Boundaries
- NEVER commit or stage audio files (`*.wav`, `*.flac`, `*.mp3`, `*.ogg`), voice/AI model weights (`*.pth`, `*.index`, `*.safetensors`, `*.ckpt`, `*.pt`, `*.bin`, `*.onnx`), personal vocal recordings, DAW project audio caches, or `studio.config.local.json`.
- Track ONLY code, sanitized templates, ComfyUI JSON workflows, style presets, prompts, lyric text files, and documentation.
- Never hardcode machine-specific absolute paths inside tracked `.ps1` or `.json` files. Resolve the repo root dynamically via `$PSScriptRoot` and read local paths from gitignored `studio.config.local.json`.
- Never run `git push` automatically; leave committing/pushing to user approval after the final audit.

## Pipeline Architecture
1. **ComfyUI Graph A (`Workflows\01_draft_yue2_api.json`):** Song drafting with YuE2 (`m-a-p/YuE2-3B`, ComfyUI's native core nodes, int8 checkpoint by default) in two jobs: plan an editable ABC score (melody, chord symbols, `M:` meter, `Q:` tempo, `K:` key), then render takes from it (`Scripts\New-SongDraft.ps1`; `-PlanOnly` saves the score to edit, `-AbcPath` renders from it). Styles and vocal personas come from `Styles\genre_presets.json` as short comma lists; YuE2 has no BPM/key/meter inputs, so the preset's values are checked against the score, which is re-planned until key and meter match, and `draft_meta.json` records what went in plus each take's measured tempo. `Scripts\Export-SongSheet.ps1` turns the take's score and lyric into a guitar chord chart, a lead sheet and a guide MIDI (the score is YuE2's plan, not a transcription: check by ear). ACE-Step 1.5 (2B tier only: `Workflows\01_draft_acestep_api.json`, `Scripts\New-SongDraftAceStep.ps1`, prose presets in `Styles\acestep_presets.json`) stays as the fallback.
2. **ComfyUI Graph B (`Workflows\02_finish_stems_rvc_api.json`):** Runs ONLY on a chosen winning WAV—Mel-Band RoFormer vocal split -> Hybrid Demucs 3-stem instrumental split -> optional RVC v2 vocal swap -> lossless WAV exports. YuE2 takes end where the score ends, so `Scripts\Set-SongEnd.ps1` leaves them alone unless given `-EndSec`; for ACE-Step takes it trims every stem to end two bars after the last sung line (with a one-bar fade), since ACE-Step keeps the band playing for the full draft duration; originals stay in the export's `untrimmed\` folder.
3. **MorningDAW + `morningdaw` MCP:** Grid lock, Rhythm-to-MIDI (drums), Melody-to-MIDI (bass/lead), Vocal Strip polish, and MCP-driven mixing/arrangement. The mix prompt defaults to the acoustic option (real bass and drums lead). For free VST3/CLAP instrument, sampler, loop-slicer, and royalty-free sample recommendations (drums, bass, guitars, folk/roots, synths), refer to `Docs/MORNINGDAW_FREE_INSTRUMENTS.md`.
4. **Release:** `New-ReleasePackage.ps1` + `Build-FaircampSite.ps1` for artist `Briar & Brimstone`, label `Clever Misfits`, Faircamp at `clevermisfits.com/briar-brimstone/`. ISRCs come from the one shared Clever Misfits ledger (`IsrcLedgerPath`; not created yet, and this repo refuses to mint without it).

## Vocals
- Until the artist's own voice model is trained, the lead vocal is **YuE2's own generated voice** (ACE-Step's for fallback drafts): `Export-SongStems.ps1` skips RVC when neither `-VoiceModel` nor `DefaultVoiceModel` is set, and `02_vocals_orig` is the lead.
- Never describe the YuE2 (or ACE-Step) voice as the artist singing. Release paperwork must disclose it as an AI-generated vocal; `New-ReleasePackage.ps1` words this from `track_meta.json`. Its Symphonic paperwork still names ACE-Step 1.5 (Apache-2.0); how to word YuE2's licence to the distributor is the user's release-identity question, settled before the first Symphonic release of a YuE2 song (the same open item as Motley Pirates' Phase 6).
- YuE2 weights are **CC BY-NC 4.0** (with the authors' creator permission). The user accepted this for their use as an individual creator when moving all three projects to YuE2 (2026-12-04): do not block on it, but always record the model and license in `draft_meta.json` / `track_meta.json` so release paperwork can disclose it.
- Duet and gang-vocal songs hold several singers in one vocal stem (presets with `"multi_voice": true`); never RVC-convert them (it would turn every voice into one).
- Traditional / public-domain lyrics are released with `-LyricsSource Traditional` and credited as arrangements only.

## Song Research
- New song ideas come from the `song-opportunity-research` skill (`.claude/skills/song-opportunity-research/SKILL.md`), which defaults to a **0-credit YouTube Music direct pass** (autocomplete, Songs tab, indie artist pages, community playlists, and comments) plus a **0-credit X/Bluesky social pulse** (listener requests, genre talk, upcoming shows/games/films; read only, in the built-in browser with the user signed in; Reddit is refused by all of Claude's tools) and outputs a **Targeted vidIQ Follow-Up Queue**. Reports go to `Research/`; `Research/skip_list.md` carries over between runs, and `Research/seasonal_calendar.md` sets the holiday windows and drafting/release deadlines that steer the rotated seed.
- vidIQ MCP calls are **opt-in only** (run only when the user explicitly asks for vidIQ) and must build on the latest YouTube Music direct report so credits target near-misses, specific video IDs, and YTM-proven keywords. Always run the skill's pre-flight `vidiq_balance` check and stay inside the chosen budget.

## Operating Rules
- Never guess ComfyUI node class names, input keys, or widget indices. Always inspect `http://127.0.0.1:8188/object_info` before generating workflow JSONs.
- Keep all intermediate audio lossless (WAV). Never convert to MP3 during pipeline stages.
- Run the Verification Gate at the end of each phase (`Scripts/Test-Workflows.ps1`, `Scripts/Test-StudioEnv.ps1`). Do not proceed if any check fails.
- Pause and ask the user ONLY at explicit Human Checkpoints (e.g., media drive choice if needed, recording vocals, GUI installer steps, listening to drafts and RVC checkpoints).
