# Handoff: build `music-motleypirates-workflow` (pirate / sea-shanty music, YuE2 + MorningDAW)

**For:** the AI coding agent working in the new `music-motleypirates-workflow` repo.
**From:** the `music-briar-brimstone-workflow` session, 2026-12-03.
**Goal:** copy the Briar & Brimstone song pipeline (ComfyUI drafting → stems → MorningDAW → release, plus the `song-opportunity-research` skill), swap the drafting model from ACE-Step 1.5 to **YuE2**, and retarget everything at pirate / sea-shanty music, using the research findings in section 6.

Read the whole document before writing code. Paths below are relative to the folder that holds both repos (`clevermisfits/github/`). Machine paths come from `studio.config.local.json`, never from tracked files.

---

## 1. Decisions already made (do not re-litigate)

| Topic | Decision |
|---|---|
| **Source toolset** | Copy, don't share. Copy from `../music-briar-brimstone-workflow` (its newest commit on `main`), the same way Briar & Brimstone was copied from `music-speakeasy-workflow` (see that repo's `Docs/DECISIONS.md`, entry 2026-12-01). Fixes to shared scripts may belong in all three repos; say so when you make one. |
| **Drafting model** | **YuE2** (m-a-p/YuE2-3B), already installed and working in the shared ComfyUI as **native core nodes**. Do not install a custom node pack for it. |
| **YuE2 license** | Weights are CC BY-NC 4.0. The user has reviewed this and decided it is fine for their use as an individual content creator. Do not block on it. Do record the model and its license in `draft_meta.json` and `track_meta.json` so release paperwork can disclose it. |
| **Shared install** | Same ComfyUI install, models, `RvcModelsDir` and MorningDAW as the sibling repos. Own `workspace/` (MediaRoot) and own ComfyUI output/upload subfolder (`music-motleypirates/`). |
| **Vocals** | Same rule as Briar: until the artist's own voice model is trained, the lead vocal is the model's generated voice (`02_vocals_orig`), disclosed as AI-generated. Gang/crew vocals and duets must **not** be RVC-converted. |
| **Git** | Commit directly to `main` (user preference). Never push. Never commit audio, weights or `studio.config.local.json`. |

## 2. Open questions for the user (ask at the first Human Checkpoint)

1. **Artist name.** The repo name suggests `Motley Pirates`. Confirm the exact spelling and punctuation used on releases.
2. **Faircamp URL.** Proposed: `https://clevermisfits.com/motley-pirates/` (its own GitHub Pages repo, like `/briar-brimstone/`). Confirm.
3. **Release genre** for Symphonic (e.g. `Folk` or `World`). Briar uses `Country`.
4. **ISRC ledger.** All Clever Misfits projects mint under one registrant code, so `IsrcLedgerPath` must point at the **same** shared ledger file Briar uses. Confirm its location; do not create a second ledger.
5. **Symphonic plan.** Briar's `DISTRIBUTION_RUNBOOK.md` notes that Symphonic Starter covers one primary artist. A third artist name may need a different plan.

---

## 3. YuE2 in this ComfyUI install (inspected 2026-12-03 from `/object_info`)

Re-run `Scripts/Export-NodeSchemas.ps1` against the live server before you build anything. These notes are a map, not a substitute: never guess node class names, input keys or widget indices.

**Nodes** (`python_module: comfy_extras.nodes_yue2`, core ComfyUI, no custom pack):

| Node | Inputs (required) | Outputs |
|---|---|---|
| `YuE2GenerateABC` | `clip`, `style` (STRING), `lyrics` (STRING), `seed`, `mode` (`full` \| `melody`), advanced: `max_abc_tokens` 8192, `temperature` 0.7, `top_p` 0.9, `top_k` 30, `repetition_penalty` 1.005, `penalty_window` 100 | `abc` (STRING) |
| `YuE2GenerateMusic` | `clip`, `style`, `lyrics`, `abc` (empty = no score, "off" mode), `seed`, `mode`, `max_duration` (default 360 s, max 900; an upper bound, generation can stop earlier), `temperature` 1.0, `top_p` 0.95, `top_k` 100, `repetition_penalty` 1.2; optional `cfg_scale` | `CONDITIONING`, `FLOAT` (seconds) |
| `EmptyYuE2LatentAudio` | `seconds` (wire it from `YuE2GenerateMusic`'s FLOAT), `batch_size` | `LATENT` |

**Checkpoints** (`CheckpointLoaderSimple.ckpt_name`): `yue2_3b_bf16.safetensors` and `yue2_3b_int8_convrot.safetensors`. `CLIPLoader.type` also offers `yue2`.

**The working reference graph** is the user's saved workflow `user/default/workflows/audio_yue2_text2music.json` under `ComfyUiRoot` (also the `blueprints/Text to Music (YuE2).json` blueprint). Its wiring, inside a subgraph:

```
CheckpointLoaderSimple ──MODEL──────────────────────────────► KSampler (steps 32, cfg 1, dpm_2, sgm_uniform)
          ├──CLIP──► YuE2GenerateABC ──abc──► YuE2GenerateMusic ──CONDITIONING──► KSampler.positive
          │                                   │        └──CONDITIONING──► ConditioningZeroOut ──► KSampler.negative
          └──CLIP──────────────────────────────┘        └──FLOAT seconds──► EmptyYuE2LatentAudio ──► KSampler.latent
          └──VAE──► VAEDecodeAudio ◄── KSampler.LATENT
One seed node feeds YuE2GenerateABC, YuE2GenerateMusic and KSampler.
A boolean switch replaces the ABC with an empty string to skip score planning.
```

Export that graph in **API format** (flatten the subgraph) as `Workflows/01_draft_yue2_api.json`, then change only what the pipeline needs:

- **Save as WAV, not FLAC.** The reference graph ends in `SaveAudioAdvanced` (FLAC, 16-bit). Replace it with `HighQualityAudioSaver` (ComfyUI-HQ-Audio, already installed and pinned): `format = "WAV"`, `sample_rate = "Input Native"`, `bit_depth = "32-bit float"`. Read Briar's `Docs/DECISIONS.md` (2026-11-27 entries) for why, and for its swallowed-write-error caveat (scripts must check every expected WAV exists).
- **Checkpoint choice.** Start with `yue2_3b_int8_convrot.safetensors` (the subgraph's own default) because the project's GPU budget is 8 GB. Make the checkpoint a script parameter / preset field so bf16 can be compared by ear. Record peak VRAM and render time per take in `draft_meta.json`. Upstream's own figures (RTX 4090, bf16, ~3.6 min song) are about 11 GiB peak VRAM and 71 s, so expect longer on this machine.
- **Two-stage drafting is a feature, not a cost.** YuE2 writes an editable **ABC score** (melody + chords) before it renders audio. Use it:
  - `New-SongDraft.ps1 -PlanOnly` runs only `YuE2GenerateABC` and saves `score.abc` next to the lyric.
  - A normal run either generates the score or takes an edited one (`-AbcPath`), then renders `-Variations` takes from it with distinct seeds.
  - Save every take's ABC with its WAV, so a winning melody can be re-rendered in a new style.

### Replacing ACE-Step's BPM / key / time-signature locks

ACE-Step took `bpm`, `keyscale` and `time_signature` as node inputs. **YuE2 has no such inputs.** Tempo, key and meter live in the ABC score (standard ABC headers are `M:` meter, `Q:` tempo, `K:` key) and in the style text. Before you design this, generate a few scores and read YuE2's actual ABC dialect. Then:

1. Keep `bpm`, `key` and `time_signature` in each preset as the **intended** values.
2. After the ABC stage, compare the score's headers to the preset. If they differ, either rewrite the headers (only if a re-render proves YuE2 honours an edited header), or warn and let the user pick.
3. Write the values that actually went into the render to `draft_meta.json`. `Open-SongInDaw.ps1` needs a real BPM for MorningDAW's grid; if the score's tempo can't be trusted, measure it from the audio and say so.

### Other ACE-Step-specific code to revisit

- **`syllables_per_sec` duration sizing.** ACE-Step filled the whole requested duration, so Briar sized the draft from the lyric. YuE2's `max_duration` is only a ceiling and it can stop early. Test whether sizing is still needed; keep a generous ceiling either way.
- **`Set-SongEnd.ps1`.** Briar trims the band vamping after the last line. Check whether YuE2 drafts end cleanly. Keep the script if they don't.
- **Caption rules.** Briar's `genre_presets.json` `_about` text and `reports/ACE Step music quality practices.md` are ACE-Step guidance. Do not carry them over as truth for YuE2. Upstream's style examples are short comma lists naming genre, instruments, vocal character, mood and tempo, e.g. `Jazz-funk, warm lead vocal, Rhodes piano, electric bass, tight drums`. Lyrics use `[Verse]`, `[Chorus]` etc. sections separated by blank lines.
- **`Test-Workflows.ps1`.** It checks presets' keys and time signatures against ACE-Step's node schema. Retarget it at YuE2's schema and at whatever the preset fields become.
- **Graph B (`02_finish_stems_rvc_api.json`)** should work unchanged: YuE2 renders 48 kHz stereo, the same input rate as ACE-Step drafts, and the separators output 44.1 kHz stems. Verify with one real draft.

---

## 4. Build order (one phase at a time, Verification Gate after each)

1. **Scaffold.** Copy the repo. Rename identity: `ArtistName`, `FaircampSiteUrl`, ComfyUI subfolder `music-motleypirates/`, default genre. Rewrite `README.md`, `CLAUDE.md`, `AGENTS.md` and `Docs/DECISIONS.md` (start a fresh log, with a first entry recording the copy and the YuE2 switch). Drop Briar's lyrics, research reports, skip list and title backlog; keep the folder structure, `Research/README.md` and `calibration.md` (emptied).
2. **Graph A on YuE2** (section 3). Export node schemas, build `01_draft_yue2_api.json`, adapt `New-SongDraft.ps1`. Smoke test: one 45-second instrumental take, then one sung take. **Human Checkpoint:** the user listens.
3. **Presets** (section 5). **Human Checkpoint:** listen to one take per preset; tune the style text only from what was heard.
4. **Graph B + DAW handoff.** Run `Export-SongStems.ps1`, `Test-VocalLyrics.ps1` and `Open-SongInDaw.ps1` on a real YuE2 draft. Adapt `DawPrompts/02_hybrid_mix_chain.md` (section 7).
5. **Research skill** (section 6). Adapt `.claude/skills/song-opportunity-research/` and its `.agents/` mirror, `Research/seasonal_calendar.md`, a new `skip_list.md` and `title_backlog.md`.
6. **Release stage.** `New-ReleasePackage.ps1` provenance text must name YuE2 (not ACE-Step) as the source of the generated vocal and music. `Build-FaircampSite.ps1` targets the new site.

Run `Scripts/Test-Workflows.ps1` and `Scripts/Test-StudioEnv.ps1` at the end of every phase. Do not continue if either fails.

---

## 5. Genre presets to start from (starting points: tune by ear)

These come from the research in section 6. Tempo and meter are suggestions to test, not measured facts. Write the style text in YuE2's comma-list form.

| Preset | Sound | Suggested start | Persona |
|---|---|---|---|
| `celtic-shanty-pop` | Modern story-song shanty with pop production: fiddle, tin whistle, acoustic guitar, bodhrán, big gang-vocal chorus (Sail North's lane) | ~100-120 BPM, minor, 6/8 or 4/4 | lead tenor/baritone + crew |
| `bass-shanty` | Near a cappella work shanty led by a very deep bass voice, stomps and claps, crew answering each line | ~90-110 BPM, minor, 4/4 | bass lead + crew |
| `dark-sea-shanty` | Brooding ghost-ship shanty: drone, low strings, distant crew, storm atmosphere | ~70-90 BPM, minor, 6/8 | deep male lead + crew |
| `maritime-folk-ballad` | Slow sea ballad (Stan Rogers / Newfoundland tradition): voice, guitar, fiddle, concertina | ~70-90 BPM, 3/4 or 4/4 | solo male or female folk lead |
| `pirate-pub-rock` | Rowdy tavern pirate folk-rock: accordion, fiddle, driving drums, shout-along chorus | ~130-160 BPM, 4/4 | rough male lead + crew |

Personas to define: a **bass shantyman** (the bass-singer shanty voice: Briar's `male-growl` persona is the closest existing description), a **tenor/baritone storyteller**, a **female folk lead**, and a **crew** (gang vocals answering the lead). Crew songs hold several voices in one stem, so they skip RVC like Briar's duets.

The user's saved workflow already has a first pirate style attempt (a prose list of fiddles, fifes and tin whistles, bodhráns and drums, lutes, mandolins and guitars). Use it as a reference for instrument choices, but rewrite it in the short comma-list form.

---

## 6. Research findings to build the skill on (2026-12-03, 0 credits)

Gathered from YouTube Music (built-in browser), Last.fm tag and similar-artist pages, the Hugging Face model card and web search. Figures are as observed on 2026-12-03. Re-check them on the skill's first real run rather than citing them as current.

### Anchor artist: Sail North

- Self-described "celtic shanty pop": story songs by an anonymous frontman called "The Captain", started late 2023.
- YouTube Music: **875K monthly audience, 309K subscribers**.
  - Top songs: *Tale of The Shadow* 41M plays, *Bones* 35M, *Against The Tide (The Captain's Tarantella)* 22M, *Santiana* 2.4M, *Kraken (The Cup Shanty)* 2M.
  - Newest single: a Christmas shanty, *God Rest Ye Weathered Sailormen* (267K plays).
  - Also has a cover of *Bink's Brew* (One Piece).
- Last.fm tags: sea shanty, folk, folk rock, celtic pop, maritime folk. Some listeners dispute the "shanty" label.
- Similar artists:
  - Last.fm: Nathan Evans, The Longest Johns, The Wellermen, The Amazing Devil, Delta Rae, Great Big Sea, Blackmore's Night.
  - YouTube Music "Fans might also like": MythicTune, Ebucs, Red Rob, Silva Hound, ToonFanatic, SIWEL. That points to a **fandom / game / fantasy audience**, not only a folk one.
- Treat Sail North as a benchmark of what the lane can reach. It is far over the skill's 100K small-channel cap, so it is never small-channel proof.

### Genre and sub-genre vocabulary

| Term | Example acts | YouTube Music evidence |
|---|---|---|
| **Celtic shanty pop** | Sail North | Top autocomplete for both `shanty pop` and `celtic shanty` |
| **Sea shanty** (revival) | Nathan Evans, The Longest Johns, The Wellermen | `sea shanty` → medley, playlist, wellerman, metal |
| **Bass-singer shanty** | The Wellermen, Bobby Bass, Ebucs, Big Brev | *Hoist The Colours (Bass Singers Version)* 95M plays |
| **Dark sea shanty** | Elyan (*Wellerman (Epic Dark Gothic Orchestral)*, 374K) | `dark shanty` → dark sea shanty, sea shanty dark, dark shanty music, sea shanty dark voice |
| **Maritime folk** | Stan Rogers, Great Big Sea, North Cape | Last.fm tag |
| **Pirate folk** | Ye Banished Privateers, The Dread Crew of Oddwood | `pirate folk` → pirate folk music, pirate folk songs, pirate folk metal |
| **Pirate punk / Celtic punk** | The Dreadnoughts, The Rumjacks | Last.fm tags |
| **Pirate metal** | Alestorm, Rumahoy, Storm Seeker | Out of lane (like trap/metal covers in Briar) |
| **Game / film shanties** | Sean Dagher (Assassin's Creed IV: Black Flag, *Leave Her Johnny* 45M) | Listening contexts, not artists to copy |

Autocomplete noise to filter out:
- `pirate` → Pirates of the Caribbean theme, "pirate token" (a rap song)
- `pirate song` → kids' songs, Kenny Chesney
- `sailor song` → Gigi Perez (a pop hit)

Use `sea shanty`, `dark sea shanty`, `celtic shanty`, `pirate folk` and `pirate shanty` as the 2-3 word seeds.

### What the "dark sea shanty" Songs tab looks like

- **Top:** big established tracks (95M, 45M, 3.8M plays).
- **Middle:** a few mid-size channels (DigBar's pirate shanty 2.4M, Colm R. McGuinness 462K, Elyan 374K).
- **Bottom:** a long tail of channels that look AI-generated (generic names like "Sea Shanty Guerrilla", "Pirate Sea Shanty", "The Men Of Black Water", "Myth Echo Realm"; mass-produced album titles). Their tracks have **2 to 1,100 plays**.

Two conclusions:
- Generic AI pirate shanties already flood the bottom of search and get no traction. The skill should tag them `AI` and keep them as competitors, as Briar's does.
- Briefs need a real story hook (Sail North's success is story songs), not just "a pirate shanty".

### Skill adaptation checklist

- **Seeds.** Constant core seed: `sea shanty`. Rotating slots: `dark sea shanty`, `celtic shanty`, `pirate folk`, `maritime ballad`, `bass shanty`.
- **Established anchors to exclude** as small-channel proof: Nathan Evans, The Longest Johns, The Wellermen, Sail North, Great Big Sea, Stan Rogers, Santiano, The Fisherman's Friends, Alestorm, The Dreadnoughts, Ye Banished Privateers, Sean Dagher, plus official game and film soundtrack uploads.
- **Narrative angles:** ghost ships and drowned crews, sirens and krakens, mutiny, press-gangs and deserters, whaling, shipwreck and lighthouse keepers, treasure and curses, rum and tavern songs, homecoming and widow's walk, storms and Cape Horn, Christmas at sea.
- **Listening contexts:**
  - Pirate games and films (Pirates of the Caribbean, Assassin's Creed IV: Black Flag, One Piece).
  - Tabletop RPG and tavern ambience: YouTube Music has "Sea Shanties For Dungeon Masters" style albums.
  - Writing and reading playlists, Renaissance faires.
  - Verify other candidates (e.g. sea-themed games or series releasing soon) on Reddit before listing them.
- **Reddit pulse.** Swap Briar's country subreddits for shanty, folk, maritime, pirate and Celtic communities. On the first run, record which exist and are active, and skip-list dead ones. Do not assume any subreddit name exists.
- **Seasonal calendar.** Rebuild `Research/seasonal_calendar.md` for this lane. Candidates:
  - International Talk Like a Pirate Day (19 September)
  - Halloween (ghost ships, drowned sailors)
  - Christmas (Sail North's 2026 Christmas shanty is a precedent)
  - New Year's (parting and drinking songs)
  - Summer sailing and Renaissance-faire season

  Compute every date and deadline with PowerShell, not by hand.
- **Rubric.** Copy `rubric.md` unchanged, except that "catalog fit" now means a preset and persona in this repo's `Styles/genre_presets.json` can make the song.

---

## 7. MorningDAW and mixing

- MorningDAW and its MCP server are shared. Registration (`Register-MorningDawMcp.ps1`) is already done on this machine, so don't re-run it unless the port or token changed.
- Adapt `DawPrompts/02_hybrid_mix_chain.md` from Briar's acoustic-roots version:
  - Real instruments lead; keep any synth bass muted or very low.
  - Use a wooden-room ambience (tavern, ship's hold) rather than a plate.
  - Gang vocals get width and a little room; the lead stays centred and dry-ish.
  - High-pass `05_other` with accordion, concertina, fiddle and whistle in mind.
- Rhythm-to-MIDI on stomps, claps and bodhrán may be unreliable; let the user decide per song.
- For free instruments (fiddle, accordion, concertina, tin whistle, bodhrán), start from Briar's `Docs/MORNINGDAW_FREE_INSTRUMENTS.md` and extend it for this lane.

---

## 8. Guardrails specific to this lane

- **No recreations of copyrighted pirate songs.** *Hoist the Colours* (Pirates of the Caribbean), *Bink's Brew* (One Piece), game soundtrack originals, and Sail North's own songs are copyrighted. Briefs must be original premises. Never transcribe their lyrics. Cover versions are a separate licensing question for the user, not something the pipeline does by default.
- **Don't imitate Sail North's brand.** No anonymous "Captain" persona, no lookalike titles or art. Build this artist's own identity.
- **Traditional shanties** (e.g. *Santiana*, *Leave Her Johnny*, *Randy Dandy Oh*, *Wellerman*) can be released with `-LyricsSource Traditional` and credited as arrangements. Only do this after the public-domain status of the specific words and tune is checked against a source and recorded in `Lyrics/README.md`. Never assert it without a source.
- **All of Briar's rules carry over:** Windows-native PowerShell only (no Python wrappers), lossless WAV through every stage, no machine paths in tracked files, `Test-Workflows.ps1` scans for them, the Verification Gate after every phase, and pausing only at Human Checkpoints.

## 9. Sources

- YuE2 model card: https://huggingface.co/m-a-p/YuE2-3B
- ComfyUI's own YuE2 nodes: `comfy_extras/nodes_yue2.py` in the local ComfyUI install, inspected via `http://127.0.0.1:8188/object_info`
- Sail North on YouTube Music: https://music.youtube.com/channel/UCfvoJYTTSkOKstV4-cy8ZWA
- Sail North on Shazam: https://shazam.com/artist/sail-north/1705295862
- Last.fm, Sail North: https://www.last.fm/music/Sail+North/+tags and https://www.last.fm/music/Sail+North/+similar
- Last.fm tags: https://www.last.fm/tag/pirate+folk/artists, https://www.last.fm/tag/pirate+punk/artists, https://www.last.fm/tag/sea+shanty/artists
- Ye Banished Privateers: https://en.wikipedia.org/wiki/Ye_Banished_Privateers
- Sea shanty background: https://en.wikipedia.org/wiki/Sea_shanty and https://hakaimagazine.com/article-short/sea-shanty-revival/
