# Decisions

Choices that shape how the pipeline is built, with the evidence behind them. Newest first.

Entries dated 2026-11-27 were made in `music-speakeasy-workflow`, which this toolset was copied from on 2026-12-01; they still apply here.

## 2026-12-04 — Graph A drafts with YuE2; ACE-Step stays as the fallback

**Decision.** Briar & Brimstone now drafts with YuE2 like Motley Pirates and Speakeasy, so all three projects share one drafting pipeline: an editable ABC score, then sung takes, then a chord chart, lead sheet and guide MIDI.
- **Graph A.** `Workflows/01_draft_yue2_api.json` and `Scripts/New-SongDraft.ps1` are Motley Pirates' (no vocal cue: the YuE2 vocal is the lead here). It plans a score (`YuE2GenerateABC`), re-plans until key and meter match the preset, then renders takes from it (`-PlanOnly`, `-AbcPath`). Each take is saved with its `.abc`, and `draft_meta.json` records the score's headers, the measured tempo, and the model and licence.
- **Song sheets.** `Scripts/Export-SongSheet.ps1` (with Speakeasy's section-pairing fix) and the ABC tool checks in `Test-StudioEnv.ps1` (`abcm2ps`, `abc2midi`, keys `AbcM2psExe` / `Abc2MidiExe` in the example config).
- **Shared helpers.** `StudioCommon.psm1` is Speakeasy's: score helpers (`Get-AbcHeader`, `Set-AbcTempo`, `ConvertTo-KeySpec`), `Measure-AudioTempo`, a YuE2 `Test-LyricSheet` and the ACE-Step `Test-AceStepLyricSheet`. `Set-SongEnd.ps1` trims only ACE-Step takes. `Export-SongStems.ps1` points YuE2 exports to the lyric audit and the sheet. `Test-Workflows.ps1`, `Install-ComfyAudioStack.ps1` and `Export-NodeSchemas.ps1` cover YuE2 too, and `node_schemas.json` was re-exported.
- **Presets.** `Styles/genre_presets.json` is rewritten as YuE2 comma lists from the same words, keeping the six presets, four personas, keys, meters and tempos. It adds `checkpoint` (int8), `max_duration` (300) and `multi_voice` (true only for `brimstone-gospel`, the duet with gang vocals). `southern-gothic`'s 6/8 tempo is now in quarter notes, 102 (a dotted-quarter pulse of 68, the old value); this reading of the old 68 is a guess, so check it by ear.
- **ACE-Step fallback.** The old drafter is `Scripts/New-SongDraftAceStep.ps1`, with its prose presets in `Styles/acestep_presets.json`.
- **Docs.** CLAUDE.md, README, `Lyrics/README.md` (YuE2 lyric rules first) and the research skill's `TEST SHORT` demo rule (`-PlanOnly`, then `-AbcPath` with a ceiling sized from the score) are updated.

**Why.** You asked for YuE2 as the primary model in all three projects, with the ABC score, MIDI, chord charts and song sheets. YuE2 writes an editable score with chord symbols, which ACE-Step cannot, and its takes end where the score ends. The CC BY-NC 4.0 weights are accepted for your use as an individual creator, as in Motley Pirates; the model and licence are recorded in every draft.

**Smoke test (2026-12-04, int8, `smoke_test.txt`, `dark-country`, `-MaxDuration 60 -Variations 1`).**
- **Plans.** E minor was asked for; three plans came back D#m, Dm (2/4) and Dm, all at `Q:1/4=75`, so none matched the preset's key. The first plan was kept. Speakeasy and Motley Pirates saw the same key drift.
- **Render.** The take rendered in 23.4 s with a GPU peak of 5887 MiB. It was cut off at the 60 s ceiling, and its tempo measured 148.3 BPM (double time).
- **Sheet.** `Export-SongSheet.ps1` placed all 6 lyric lines, found the chords D#m, C#, G# and F#, and wrote `chord_chart.txt`, `lead_sheet.abc` / `.xhtml` / `.pdf` and `guide.mid`.
- **Not heard yet.** The take is in `workspace/Drafts/2026-12-04-yue2-smoke-test`, for the listening checkpoint.

**Still open.**
- **Symphonic wording.** The Symphonic paperwork from `New-ReleasePackage.ps1` still names ACE-Step 1.5 (Apache-2.0), as in Motley Pirates and Speakeasy. Settle how to word YuE2's licence before the first Symphonic release of a YuE2 song.
- **Lyric files.** The existing lyric files keep their ACE-Step ending and instrumental tags. Drop those before drafting one with YuE2.

## 2026-12-04 — Shared fixes from Motley Pirates and Speakeasy

**Decision.**
- **Stems metadata.** `Export-SongStems.ps1` copies the draft's `generator` block, the preset, `multi_voice` and a `lead_vocal` note into `track_meta.json`, and never RVC-converts a `multi_voice` preset (none here is one yet). `New-SongDraft.ps1`'s `generator` block now names the model and licence (`ACE-Step 1.5 (2B turbo)`, `Apache-2.0`).
- **Syllables.** `Get-SyllableCount` treats a vowel + "le" ending as silent ("hole", "whale", "smile"; "table" and "bottle" still count 2), so lyric lint and duration estimates stop over-counting.
- **`Wait-ComfyPrompt -OnPoll`.** An optional script block run on every poll (to sample GPU memory).
- **ISRC ledger.** `New-ReleasePackage.ps1` refuses to mint an ISRC while `IsrcLedgerPath` is empty, instead of starting `Releases/isrc_ledger.json`. All Clever Misfits projects share one registrant code and must share one ledger. No ledger existed in any repo, so nothing is lost.
- **YouTube notes.** They name the drafting model and its licence from `track_meta.json` (falling back to ACE-Step 1.5 / Apache-2.0), leave out the `ISRC:` line while it is `PENDING`, and show the site link only with `-StageFaircamp`. The Symphonic paperwork is unchanged.

**Why.** These were made in `music-motleypirates-workflow` and `music-speakeasy-workflow` (2026-12-03/04) and apply here unchanged. The ledger rule closes the case where two projects each start a ledger and mint the same ISRC.

## 2026-12-04 — Research skill: X and Bluesky replace Reddit as the social pulse

**Decision.** The `song-opportunity-research` skill's Stage 1 now reads YouTube Music and YouTube comments, then runs a social pulse on **X** and **Bluesky** in the built-in browser. You sign in there yourself, and the skill only reads. The Reddit pulse is removed. The rubric counts X and Bluesky posts the way it counted Reddit threads (criteria 3 and 4 only; one post is one source). The change was taken from `music-motleypirates-workflow` (commit `a7ea88e`, 2026-12-03). Its YuE2 demo sizing was left out, so demos stay at ACE-Step's `-Duration 45 -Variations 2`. The comments step tries YouTube Music's Comments tab first, which loaded signed out on 2026-12-04 when youtube.com watch pages showed none. `.claude/` and `.agents/` copies are kept identical.

**Why.** Reddit cannot be read by any of Claude's tools: the built-in browser, Claude in Chrome and web search all refuse reddit.com, even a page you opened. None of this repo's runs completed a Reddit pulse. X and Bluesky both load once you are signed in, and their search operators (`since:`, and `min_faves:` on X) filter to recent posts. Speakeasy made the same change on 2026-12-04.

## 2026-12-03 — Prose captions, lyric-sized durations, no automatic dry-vocal cue

**Decision.** Preset captions in `Styles/genre_presets.json` are prose in the official examples' order (genre and instruments, persona, production), anchored on attested genres (outlaw country, Southern rock, blues rock, Americana). The `outlaw-blues-rock` preset and `male-growl` persona are added from the caption that worked on "Every Saint Has a Shovel". `New-SongDraft.ps1` no longer appends "dry upfront studio lead vocals, minimal reverb, clean separation" (it is opt-in as `-DryVocalCue`, reworded). It estimates `duration` from the lyric's syllables and the preset's `syllables_per_sec` instead of a fixed 150-180 s, lints lyrics (6-10 syllables a line, known section tags, an ending tag), and drafts 5 takes by default. `Set-SongEnd.ps1` records the measured singing rate.

**Why.** ComfyUI passes the caption to ACE-Step verbatim (no LM rewrite) and forces it to fill the whole duration. The comma-tag `dark-country` caption ("dark country", upright bass + brushes, "cinematic") drew jazz-noir and film-score takes; a 180 s draft vamped for 45 s after the last lyric; our lyric lines ran about 15 syllables against an official 6-10. The official guidance treats generation as a lottery to screen 2-8 takes from. Evidence and sources: `reports/ACE Step music quality practices.md`. The new genre wording is inference and still needs listening tests.

## 2026-12-01 — Briar & Brimstone is a copy of the speakeasy toolset, not a shared library

**Decision.** The scripts, workflows, prompts and docs were copied from `music-speakeasy-workflow` (its working tree, including the then-uncommitted release stage) into this repo and adapted. Both projects use the same ComfyUI install, models, `RvcModelsDir` and MorningDAW. Each has its own `workspace/` (MediaRoot) and its own ComfyUI output/upload subfolder (`music-briar-brimstone/`), so drafts and stems never mix.

**Why.** The user asked for a separate workflow, and the genre changes touch the draft script, the mix prompt and the release paperwork. A shared module would couple two catalogs whose defaults now differ. The cost is that a fix to a shared script (e.g. `StudioCommon.psm1`, Graph B) must be applied in both repos.

**Shared state that must stay shared.** ISRCs: both projects mint under the same registrant code, so both must use one ledger (`IsrcLedgerPath`, added here). The speakeasy repo does not read `IsrcLedgerPath` yet.

## 2026-12-01 — Lead vocal is ACE-Step's own singer until the artist's voice model is trained

**Decision.** `Export-SongStems.ps1` skips the RVC swap when neither `-VoiceModel` nor `DefaultVoiceModel` (new config key) is set, so `02_vocals_orig` (the ACE-Step vocal) is the lead. Setting `DefaultVoiceModel` after `Deploy-VoiceModel.ps1` turns the swap on for every export with no graph change.

**Why.** The only catalogue RVC voices in TTS-Audio-Suite (Claire, Sayano, Mae_v2, Fuji, Monika) are young female voices that do not fit gravelly baritones or smoky altos, and converting would only make the vocal worse. ACE-Step can be steered to the right singer from the style caption (personas in `Styles/genre_presets.json`). Third-party RVC models were not chosen because their voice rights are often unclear.

**Consequences.** Releases carry a synthetic lead vocal. `New-ReleasePackage.ps1` now writes the provenance (Copyright Office claim, Symphonic note, YouTube credits) from the actual vocal source (`own`, `synthetic`, `third-party`) instead of always claiming the artist's own voice, and adds a QC warning when it is not the artist's voice. Duet stems hold both singers and must not be RVC-converted.

## 2026-12-01 — Genre presets in `Styles/genre_presets.json`

**Decision.** `New-SongDraft.ps1` takes `-Preset` (dark-country, southern-gothic, appalachian-outlaw, murder-ballad, brimstone-gospel) and `-Persona` (male-baritone, female-alto, duet). A preset supplies the style caption, persona and default BPM, key, time signature and duration; explicit parameters win and `-Style` is appended. `draft_meta.json` records both. `Test-Workflows.ps1` checks every preset's key and time signature against `node_schemas.json`.

**Why.** Consistent captions give a consistent artist sound across songs, and the genre leans on 3/4 and 6/8 and minor keys that are easy to forget per run. Keeping the data in JSON lets presets be tuned after listening without touching code.

## 2026-12-01 — Mix prompt tuned for acoustic roots music

**Decision.** `DawPrompts/02_hybrid_mix_chain.md` defaults to the acoustic option (audio bass and drums lead; the Melody-to-MIDI synth bass stays muted or at about -18 dB), handles no-drum styles, uses a `Chamber` reverb return (`FX · Room`) and a country slapback (`FX · Slapback`, a 1/16 note clamped to 90-140 ms, one repeat) instead of a plate and a ping-pong 1/8 delay, and high-passes `05_other` lower (70-90 Hz) for pump organ, bowed bass and resonator body.

**Why.** Plates and ping-pong delays sound modern and electronic; slapback and small rooms are the genre's sound. A synth bass under an upright bass sounds wrong.

## 2026-12-01 — Release identity: artist Briar & Brimstone, label Clever Misfits, own Faircamp catalog

**Decision.** `ArtistName` = `Briar & Brimstone`, `RecordLabel` = `Clever Misfits`, `FaircampSiteUrl` = `https://clevermisfits.com/briar-brimstone/` (its own GitHub Pages repo, separate from the speakeasy catalog at `/music/`). Default genre is `Country`. Traditional songs are released with `-LyricsSource Traditional`, which credits the words and melody as public domain and the artist as arranger.

**Open question.** Symphonic Starter covers one primary artist; a second artist name may need a different plan (see `Docs/DISTRIBUTION_RUNBOOK.md`).

## 2026-11-27 — Stage 4 release format: 24-bit metadata-stripped WAV + JPEG cover for Symphonic, tagged FLAC + Opus/MP3 static output for Faircamp on GitHub Pages

**Decision.** `Scripts/New-ReleasePackage.ps1` writes two distinct release targets from a MorningDAW bounce:
1. **Symphonic Starter (`<slug>_symphonic_master.wav` + `cover_3000.jpg`):** 24-bit signed PCM WAV (`pcm_s24le`) at the input master's native sample rate with all metadata stripped (`-map_metadata -1 -fflags +bitexact`), paired with a `3000x3000` RGB JPEG cover (`cover_3000.jpg`). True peak is checked with `ebur128=peak=true` and must be at or below `-0.9 dBTP` (target `<= -1.0 dBTP`).
2. **Faircamp on GitHub Pages (`<MediaRoot>\FaircampCatalog\` -> `Scripts/Build-FaircampSite.ps1`):** A tagged lossless FLAC (`TITLE`, `ARTIST`, `ALBUM`, `DATE`, `ISRC`) in the gitignored local catalog directory, compiled by Faircamp with `release_downloads` restricted to `opus` and `mp3` (plus optional external `PurchaseUrl` links for lossless bundles), audited below 950 MB total and 95 MB per file.

**Why.**
- Symphonic's ingestion rules reject 32-bit float WAVs, reject PNG artwork, and warn that embedded ID3/BWF WAV chunks can stall automated store delivery; ISRCs and credits are passed in the SymphonicMS form instead.
- YouTube Content ID is explicitly left unchecked on hybrid AI-assisted tracks because Content ID requires 100% exclusive rights to every audio segment.
- Faircamp reads Vorbis comments natively from FLAC across v1.x and v2.x, while limiting generated static downloads to `opus` + `mp3` (~5–7 MB per song) keeps 100+ releases comfortably under GitHub Pages' 1 GB site limit and 100 MB per-file hard cap.

## 2026-11-27 — Stems are 44.1 kHz; drafts stay at ACE-Step's 48 kHz

**Decision.** Graph B's five stems are all 44.1 kHz 32-bit float. The RVC engine's `output_sample_rate` is set to 44100 so the converted vocal lines up with the other four. Drafts from Graph A stay at 48 kHz. Set MorningDAW projects built from stems to 44.1 kHz.

**Why.**
- Both separators work at a fixed 44.1 kHz whatever the input rate: ComfyUI-MelBandRoFormer resamples to a hard-coded 44100 (`nodes.py`), and Hybrid Demucs runs at `HDEMUCS_HIGH_MUSDB_PLUS.sample_rate` (44100). The first smoke test (48 kHz draft in) produced 44.1 kHz stems, which `Export-SongStems.ps1` flagged.
- With `output_sample_rate` left at 0, RVC returns the voice model's own rate (usually 40 kHz), which would not line up with the other stems.
- Resampling the stems back to 48 kHz inside ComfyUI is not an option: `HighQualityAudioSaver` resamples by linear interpolation. If 48 kHz stems are ever needed, resample afterwards with ffmpeg's soxr resampler.

**Evidence for float export.** The first 30-second smoke-test draft peaked at 1.148 (+1.2 dBFS) straight out of ACE-Step. A 16-bit save would have clipped it; the 32-bit float WAV kept it.

## 2026-11-27 — Graph B exports: 32-bit float WAV via ComfyUI-HQ-Audio (replaces the FLAC decision below)

**Decision.** Graph B saves each stem with `HighQualityAudioSaver` from [ComfyUI-HQ-Audio](https://github.com/yanivkarta/ComfyUI-HQ-Audio), pinned to commit `58f68fa7a43f6fc78ecb2f30998146bb7b7d8c08`, with `format = "WAV"`, `sample_rate = "Input Native"`, `bit_depth = "32-bit float"`. No headroom gain node and no FLAC-to-WAV conversion are needed.

**Why.**
- 32-bit float keeps peaks above 0 dBFS, so separated stems that overshoot are not clipped. A test tone peaking at +3 dBFS (1.4022) came out at 1.4022 with zero sample difference from the source (bit-exact). The same tone saved at `24-bit` clipped to 1.0.
- The pack is one node in one 129-line file, read in full before installing: no network calls, subprocesses or installs at import; it writes only into ComfyUI's output folder via `folder_paths`. Its only dependency, `soundfile` (0.14.0, libsndfile 1.2.2), is already in ComfyUI's Python. Nothing new was installed and the torch pins were unchanged.
- Three other packs were rejected: Comfy-MSS pulls the whole pymss stack and torchaudio resampling; CRT-Nodes brings ~20 heavy packages and normalizes clips that exceed full scale; Nova Audio Player writes relative to the working folder instead of ComfyUI's output folder and adds 31 nodes.

**Rules when using it.**
- Always set `sample_rate` to `"Input Native"`. Any other value resamples with plain linear interpolation, and the node's own default (`"192000"`) is not even one of its options.
- It swallows write errors: a failed save prints an error and the job still reports success. Scripts must check that every expected WAV exists after a run.
- `Install-ComfyAudioStack.ps1` keeps it on the pinned commit; `-Update` does not move it. Review the code again before changing the pin.

**Related finding.** ffmpeg's automatic channel conversion (`-ac 2`, or `aformat=channel_layouts=...`) clips float audio at full scale; an explicit `pan` filter does not. Any ffmpeg step on float stems that changes the channel count must use `pan`.

## 2026-11-27 — Superseded: 16-bit FLAC from ComfyUI, converted to WAV by script

**Decision (superseded the same day by the entry above).** Graph B saves each stem with ComfyUI's native FLAC save node, after an `AudioAdjustVolume` node set to about -3 dB. The routing script then converts the FLAC files to WAV with ffmpeg (bit-exact, no further loss) before they reach `ComfyExportsDir` and MorningDAW.

**Why.**
- ComfyUI 0.46.3 has no WAV save node. Its save nodes (`SaveAudio`, `SaveAudioAdvanced`, `SaveAudioMP3`, `SaveAudioOpus`) write FLAC, MP3 or Opus only, and none of the installed packs writes WAV.
- A test save (`EmptyAudio` -> `SaveAudio`, queued through the API) produced `codec flac, sample_fmt s16, 16 bits`. The graph works in 32-bit float, so the save step reduces it to 16-bit.
- 16-bit is enough for stems that will be mixed, but it cannot hold peaks above 0 dBFS. Separated stems can overshoot full scale, so the -3 dB gain before saving prevents permanent clipping. Restore level in MorningDAW.
- MP3 and Opus are lossy and stay banned for pipeline stages.

**Revisit if** a vetted custom node that writes 24-bit or 32-bit float WAV becomes worth adding.

## 2026-11-27 — Placeholder voice until a custom RVC model is trained

**Decision.** Until a custom voice is trained and deployed, Graph B uses one of TTS-Audio-Suite's catalogue voices (e.g. `Claire.pth`, downloaded on first use) so the full graph can be tested end to end. The model name is a script parameter; after `Scripts/Deploy-VoiceModel.ps1`, pass `local:<ModelName>.pth` instead. The graph itself does not change.
