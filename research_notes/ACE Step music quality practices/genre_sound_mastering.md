# Dark Country / Southern Gothic Sound from ACE-Step 1.5, and Post-Processing/Mastering AI Song Audio

Research date: 2026-12-03. Source quality labels used below: **[Official]** = model developer or platform documentation; **[Expert/Press]** = music press or reference works; **[Vendor]** = a company selling a related tool (treat as practitioner opinion); **[Suno/Udio lore - NOT ACE-Step]** = tips written for Suno or Udio, which may not carry over to ACE-Step.

## Q1. What musical elements define the dark country / Southern Gothic / dark Americana sound?

### Takeaway
Gothic or dark country is usually described as slow to mid-tempo (about 60-100 BPM), minor or modal, often in waltz or 6/8 time. The core instruments are tremolo electric guitar, banjo, fiddle, upright bass, pump organ or harmonium drones and sparse percussion. It is recorded dry and close, then given spring or room reverb. The Johnny Cash "American Recordings" reference specifically means one voice and one acoustic guitar recorded in a living room.

### Cited Findings
- **Genre definition [Expert/reference]:** Gothic country is also called gothic Americana, Southern Gothic, "the Denver sound" or dark country. It draws on early jazz, gospel, Americana, gothic rock and post-punk. — [Wikipedia: Gothic country](https://www.Wikipedia.com/wiki/Gothic_country)
- **Core instruments [genre reference site]:** The style sets "banjo, fiddle, acoustic and tremolo-laden electric guitar, upright bass, pump organ/harmonium, and sparse percussion" against "dusky reverbs and droning pedals". Other suggested colours are clawhammer banjo, lap or pedal steel, accordion, brushes and chain rattles. — [Melodigging: Gothic country](https://www.melodigging.com/genre/gothic-country)
- **Tempo and meter:** "Slow to mid-tempo (≈60–100 BPM)", mixing straight and swung feels; waltz time and 6/8 are common for ballads. — [Melodigging](https://www.melodigging.com/genre/gothic-country)
- **Keys and modes:** "Favor minor modes (Aeolian, Dorian, occasionally Phrygian) and modal mixture." Common colours are bVI and bVII chords and tonic drones. Verses are often left on unresolved chords, with resolution saved for key turns in the story. — [Melodigging](https://www.melodigging.com/genre/gothic-country)
- **Vocals:** "Vocals tend to be intimate or preacherly", with narrow melodies and call-and-response or unison harmonies that suggest church singing. — [Melodigging](https://www.melodigging.com/genre/gothic-country)
- **Guitar tone:** Electric guitar runs "clean-to-crunch with spring reverb and subtle tremolo"; baritone or hollow-body tones suit the dark, rooted timbre. Melodigging credits 16 Horsepower with bringing tremolo guitar into country forms. — [Melodigging](https://www.melodigging.com/genre/gothic-country)
- **Baritone guitar in country ("tic-tac bass"):** A muted baritone guitar doubles the bass guitar or double bass line. The technique is common in country, and the electric baritone dates to Danelectro's 1956 model. — [Wikipedia: Baritone guitar / Tic-tac bass](https://wikipedia.com/wiki/Tic-tac_bass)
- **Production approach:** "Record dry and intimate, then add natural room or spring reverb to create distance." Tape saturation and subtle noise add a weathered feel. Drones (harmonium, bowed metal, e-bow guitar) can sit under acoustic textures. Instrumental breaks should feel like "prayer or lament rather than virtuosic solos." — [Melodigging](https://www.melodigging.com/genre/gothic-country)
- **Lyric imagery:** Typical themes are "sin, redemption, murder, faith, and decay", with images such as "riverbanks, churchyards, droughts, beasts, omens". — [Melodigging](https://www.melodigging.com/genre/gothic-country)
- **Reference artists named by the genre reference:** 16 Horsepower, The Handsome Family, Wovenhand, Slim Cessna's Auto Club, Munly, Those Poor Bastards, Murder by Death, O'Death, The Builders and the Butchers, Heathen Apostles, Amigo the Devil. — [Melodigging](https://www.melodigging.com/genre/gothic-country)
- **Johnny Cash "American Recordings" (1994) production [Expert/Press]:** Rick Rubin said "The whole first album was recorded in the living room of my house". Cash was "mostly accompanied solely by" his Martin dreadnought acoustic guitar. Sessions were split between Rubin's living room and the Cash Cabin in Hendersonville, plus a live recording at The Viper Room. — [NPR: Rick Rubin on Johnny Cash](https://www.npr.org/2010/02/26/124078116/american-remembered-rick-rubin-on-johnny-cash); [Wikipedia: American Recordings](https://en.wikipedia.org/wiki/American_Recordings_(album)); [Louder: story behind the album](https://www.loudersound.com/bands-artists/johnny-cash-american-recordings-rick-rubin-story-behind-album)
- **Fiddle as co-lead with guitar** in a modern Southern Gothic band (Connor Christian and Southern Gothic): the fiddle "often tak[es] a front seat alongside the guitar". Only the teaser was readable, so no gear details. — [Guitar World interview](https://www.guitarworld.com/features/interview-connor-christian-and-jeff-spirko-sounds-southern-gothic)

### Inferences
- Translating artists into caption words (artist names are not proven to work in ACE-Step; see Q2):
  - **Cash / American Recordings** -> "sparse solo acoustic, steel-string dreadnought strum, close-miked intimate living-room recording, dry, deep weathered baritone, spoken-sung delivery".
  - **16 Horsepower / Wovenhand** -> "tremolo electric guitar, bandoneon or pump organ drone, banjo, preacherly fervent vocal, minor modal, stomping".
  - **Murder by Death** -> "cinematic dark Americana, cello, baritone croon, galloping rhythm, spaghetti western".
  - **Spaghetti western** -> "twangy reverb-drenched baritone electric guitar, whistling, trumpet, galloping snare, cinematic desert".
  - **Colter Wall / Tyler Childers** -> "traditional country, deep baritone or Appalachian tenor, fiddle, acoustic, minimal drums, raw live-band feel".

  These pairings are my own synthesis from the genre descriptions above and general knowledge. No source tested them in ACE-Step.
- The repo's existing presets (`Styles/genre_presets.json`) already match the sourced vocabulary: tremolo baritone, resonator slide, upright bass, brushes, pump organ drone, 6/8 for Southern Gothic, minor keys. Possible additions from the sources are **e-bow or bowed-metal drone, spring reverb, tape saturation, waltz (3/4), Dorian/Phrygian modal colour, chain rattles, harmonium, accordion and cello**.

### Gaps
- I found no authoritative production write-ups (Sound on Sound, Mixonline, Premier Guitar) on 16 Horsepower, Colter Wall, Tyler Childers, Nick Cave, Jamie N Commons or Ryan Bingham.
- I did not verify what the "Hidden Gems" / "Dark Country" YouTube playlists sound like. No source analysed them.

## Q2. Which genre/instrument tags work in AI music tools (ACE-Step 1.5 first, Suno/Udio secondary)?

### Takeaway
The official ACE-Step 1.5 tutorial says the caption is the main control. It recommends specific multi-dimensional captions (genre, mood, instruments, timbre, era, production style, vocal character). BPM, key and time signature go in the metadata fields, not the caption. Avoid conflicting styles and over-stacked tags, and keep `[Section - hint]` lyric tags consistent with the caption. I found no community-shared ACE-Step prompts for country or Southern Gothic that came with judged results. Suno lore says to name pedal steel and fiddle explicitly and to strip "synth/electronic/dance".

### Cited Findings (ACE-Step 1.5, official)
- **Caption is the main control [Official]:** "Caption is the most important factor affecting generated music." Dimensions: style/genre, emotion/atmosphere, instruments, timbre texture, era reference, production style, vocal characteristics, speed/rhythm and structure hints. Captions can be comma tags or natural language, and specific beats vague. — [ACE-Step 1.5 Tutorial (official repo, docs/en/Tutorial.md)](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md); mirror: [HF copy](https://huggingface.co/aTrapDeer/ace-step15-endpoint/blob/main/docs/Tutorial.md)
- **Official example vocabulary [Official]:**
  - Timbre: "warm, bright, crisp, muddy, airy, punchy, lush, raw, polished".
  - Era: "80s synth-pop, 90s grunge, 2010s EDM, vintage soul…".
  - Production: "lo-fi, high-fidelity, live recording, studio-polished, bedroom pop".

  — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- **Artist/style references [Official]:** The tutorial gives "reminiscent of Bon Iver" and "in the style of 80s synthwave" as quick ways to convey an aesthetic. It does not say artist names are reliable. — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- **Metadata belongs in its own fields [Official]:**
  - Do not put BPM, key or tempo in the caption; use `bpm`, `keyscale`, `timesignature` and `duration`. These are "guidance rather than precise commands".
  - 4/4 is the most reliable meter; "complex signatures (like 5/4, 7/8)… effects vary by style".
  - "Common keys (C, G, D, Am, Em) are stable; rare keys may be ignored or shifted".
  - Extreme BPMs (about 30 or 280) "may be unstable".

  — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- **Conflicts and tag stacking [Official]:**
  - Conflicting styles "easily lead to degraded output", and "Models are not good at resolving conflicts". To handle two styles, describe the change over time ("Start with soft strings…") or repeat the element you want reinforced.
  - Too many tags can make the model sing the tag text.
  - Caption and lyric tags must not contradict each other.

  — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- **Lyric tags [Official]:**
  - Section tags: `[Intro]`, `[Verse 1]`, `[Pre-Chorus]`, `[Chorus]`, `[Bridge]`, `[Outro]`, `[Build]`, `[Breakdown]`. A hyphen adds a performance hint, e.g. `[Chorus - anthemic]`. "Don't stack too many tags".
  - Instrument sections: `[Guitar Solo]`, `[Piano Interlude]`, `[Instrumental]`. Vocal and energy tags: `[raspy vocal]`, `[whispered]`, `[falsetto]`.
  - Aim for about 6-10 syllables per line. Uppercase signals intensity, parentheses mark backing vocals, and vowel extension is unstable.

  — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- **Model variants [Official]:**
  - Turbo (8 steps): "Best balance of creativity and semantics", the recommended first choice.
  - SFT (50 steps, supports CFG): better "detail expression and semantic parsing", but "audio clarity may be slightly inferior to Turbo".
  - turbo-shift3: "Clearer, richer timbre, but may sound 'dry,' minimal orchestration".
  - "Larger models perform relatively better on long-tail styles or instruments".

  — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- **Reference audio vs cover vs repaint [Official]:**
  - Reference audio controls global "Timbre texture", "Mixing style" and "Performance style", but not melody.
  - Cover (source audio + `audio_cover_strength` 0-1) keeps melody, rhythm, chords and orchestration while caption and lyrics change.
  - Repaint regenerates a 3-90 s interval.

  — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- **Thinking/LM caveat [Official]:** With thinking on, the LM plans the metadata, but it "has weaker caption generalization than DiT". — [HF copy of Tutorial](https://huggingface.co/aTrapDeer/ace-step15-endpoint/blob/main/docs/Tutorial.md)
- **Training data [Official/paper]:** Captions came from Gemini 2.5 Pro annotations of a "Golden Set of 5 million audio samples", distilled into an ACE-Captioner (a fine-tuned Qwen2.5-Omni). The pipeline targets "over 2,000 musical styles and 50+ languages". The VAE works on 48 kHz stereo. — [ACE-Step 1.5 paper (arXiv 2602.00744)](https://arxiv.org/html/2602.00744v1)
- **Third-party caption guidance [Vendor/docs]:**
  - The fal.ai API caps the caption at 512 characters. — [fal.ai ACE-Step 1.5](https://fal.ai/models/fal-ai/ace-step-1.5/llms.txt)
  - The Diffusers docs describe the prompt as style, genre and instruments. — [Diffusers ACE-Step docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)
- **Country prompt in the official ACE-Step v1 demo set:** "country rock, folk rock, southern rock, bluegrass, country pop". This shows the input format only; no output quality was judged. — [HF ACE-Step example params](https://huggingface.co/spaces/ZHunkirw/ACE-Step/blob/main/examples/default/input_params/output_20250426071812_0_input_params.json)

### Cited Findings (Suno/Udio lore - NOT ACE-Step; all from promotional or creator sites)
- **[Suno lore] Name the instruments outright.** Vague "twang" gets a plain electric guitar, so write "pedal steel" and "fiddle". Use the order subgenre -> tempo -> instrumentation -> vocal twang -> production era. — [HookGenius Suno country prompts](https://hookgenius.app/learn/suno-country-prompts/)
- **[Suno lore]** Use "traditional country" or "classic country" rather than "modern" for more authentic twang. Remove "synth", "electronic" and "dance" for a country sound. Helpful words: "twangy", "steel guitar", "fiddle", "honky tonk". — [HookGenius Suno cheat sheet](https://hookgenius.app/suno-cheat-sheet/)
- **[Suno lore] Community dark-outlaw style prompts** combine lap steel bends, fiddle drones, clawhammer banjo and a baritone gravelly vocal. One lists "weeping pedal steel guitar distorted tremolo baritone guitar" at 78 bpm. — [Suno playlist: dark outlaw](https://suno.com/playlist/551bc8ab-2f0c-4ebc-bf4e-bb09e4dc0254); [Suno: Gothic Country genre page](https://suno.com/music-library/genres/gothic-country)
- **[Suno lore]** Build the country prompt without overloading it, starting with the country "lane", then groove and tempo. — [Jack Righteous: country song in Suno v5](https://jackrighteous.com/es-gb/blogs/guides-using-suno-ai-music-creation/how-to-make-a-country-song-suno-v5)
- **[Suno/Udio lore, community guide]** Narrow genre and era descriptors give more consistent results than broad ones. Mixing two distant genres (e.g. country with dubstep) often lets one dominate. — [okmiku: AI music style prompts](https://okmiku.com/blog/ai-music-style-prompt)

### Inferences
- **ACE-Step caption template for this project (my synthesis of the official dimensions):** `[subgenre lane], [mood], [2-4 named instruments with roles], [timbre words: raw/warm/dry], [era: 1970s outlaw / traditional], [production: live recording, close-miked, spring reverb], [vocal persona]`. BPM, key and meter stay in the metadata fields, which the repo already does via `New-SongDraft.ps1`.
- Use common keys where possible (Em, Am, D and G are listed as stable). D minor, used by the `southern-gothic` preset, is not on the official "stable" list, so test it against Em or Am if the key drifts.
- 6/8 and 3/4 may be less reliable than 4/4 (the official doc only flags 5/4 and 7/8 explicitly). Listen for meter drift on waltz and murder-ballad presets.
- Matching instrument-section tags (`[Instrumental - pedal steel solo]`, `[Intro - tremolo baritone guitar]`) to instruments named in the caption follows the official consistency rule.
- Try turbo-shift3 for the sparse Cash-style "dry" sound, since the official doc describes it as "dry, minimal orchestration".
- The 2B model is smaller than XL, and the doc says larger models handle "long-tail" instruments better. Expect resonator, pedal steel and pump organ to render less faithfully than acoustic guitar and drums.

### Gaps
- I found no Reddit or community threads with ACE-Step 1.5 country, Americana or Southern Gothic prompts and listening results. The search returned only docs.
- There is no official ACE-Step tag vocabulary or list of supported genre names.
- It is not established whether artist names in ACE-Step captions help, hurt or are ignored.

## Q3. Known weaknesses of AI-generated country and workarounds

### Takeaway
Critics describe AI country hits as competent but generic, "Nashville pop". Creator guides say outputs drift to "pop with acoustic guitar". Their workarounds are to anchor the story and hook first, give each country instrument a role, name the likely drift and reject those takes, and change one variable at a time. ACE-Step's own docs add weaker long-tail instrument rendering on smaller models and instability on rare keys and meters. Specific evidence on pedal-steel rendering quality was not found.

### Cited Findings
- **[Expert/Press]** Mashable on the chart-topping AI track "Walk My Walk": "there's not much to distinguish this song from any other country or Bluegrass pop hit". — [AOL/Mashable review](https://www.aol.com/articles/review-hit-country-song-made-110027515.html)
- **[Expert/Press]** UnHerd called AI country songs generic, "just like much of what Nashville has been producing for the past decade". — [UnHerd](https://unherd.com/newsroom/breaking-rusts-hit-song-proves-ai-has-colonised-music/?set_edition=en)
- **[Expert/Press]** An AI-generated song topped a US country chart. — [MusicRadar](https://www.musicradar.com/music-tech/the-no-1-country-song-in-the-us-right-now-is-ai-generated)
- **[Suno-focused creator guide - NOT ACE-Step]** The guide's advice on drift:
  - If the output sounds like "Pop with acoustic guitar", fix the story, point of view and hook first rather than adding instruments.
  - Name the likely drift in advance (pop, folk, southern rock) and reject takes that become generic pop with token country instruments.
  - Give acoustic guitar, steel, fiddle, piano or banjo a role ("answer, support, lift or punctuate").
  - Change one variable at a time and compare the same section across regenerations.

  — [Jack Righteous: Country Genre Intelligence](https://jackrighteous.com/en-gb/blogs/guides-using-suno-ai-music-creation/what-is-country-music-history-sound-variations-suno-ai)
- **[Official ACE-Step]** Rare keys may be shifted and complex meters vary. Long generations "may have repetition or structure issues". Vowel extension is "unstable, sometimes ignored or mispronounced". Fixing a seed is recommended so parameter changes can be compared, with batches of 2-8 to explore. The "DiT Lyrics Alignment Score" can screen for lyric accuracy. — [HF copy of ACE-Step 1.5 Tutorial](https://huggingface.co/aTrapDeer/ace-step15-endpoint/blob/main/docs/Tutorial.md)
- **[Official ACE-Step]** Repaint (3-90 s) can fix a bad section, change lyrics while keeping melody, or extend an ending. — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)

### Inferences
- Add negative steering by omission, which the official docs support by warning against conflicting styles: never include pop, EDM or synth words. Also consider leaving "country" out of the caption when a take drifts toward modern Nashville, and lean on "traditional", "1970s outlaw", "Appalachian", "old-time", "americana noir" and "live recording" instead. This is untested.
- Repaint plus a fixed seed is the ACE-Step answer to a good take with one bad section. It avoids rerolling the whole song.

### Gaps
- I found no controlled evidence (ACE-Step or Suno) on how well pedal steel, resonator or banjo are rendered, or on twang authenticity.
- I found no ACE-Step-specific reports of country drifting to jazz or rock.

## Q4. Post-processing AI song audio: artifacts, mastering chain, loudness targets, ffmpeg, stems vs stereo

### Takeaway
The common AI-audio artifacts are high-frequency shimmer or hiss (6-14 kHz), harsh vocals (3-6 kHz), muddy and crowded low end, weak stereo placement and phase, and low or uneven loudness. Practitioner guidance says to fix artifacts at the source first (pick another take or repaint), then fix the mix at stem level, and treat mastering as polish rather than a cure. For streaming, Spotify officially normalizes to -14 LUFS integrated and advises ≤ -1 dBTP, or ≤ -2 dBTP if the master is louder than -14 LUFS. Apple (-16 LUFS) and YouTube (~-14 LUFS) figures come only from secondary sources. Two-pass ffmpeg `loudnorm` with `linear=true` and an explicit output sample rate is the standard free normalization method.

### Cited Findings - artifacts
- **[Vendor]** Shimmer is attributed to codec quantization, which produces "abnormally stable" high-frequency energy. It is measured as 6-14 kHz band energy, with heavy shimmer at about 5-7% of total energy versus 1-3% in professional masters. Mastering "can reduce it, but can't reconstruct the original harmonics". — [MasterForge: AI artifacts](https://masterforge-app.pages.dev/blog/ai-artifacts/)
- **[Creator guide, Suno-oriented]** The guide's sequence:
  - "Do not ask mastering to fix source artifacts". Decide on artifacts (compare alternate generations, regenerate locally) before mastering.
  - Use click removal locally, not over the whole track. Apply only conservative noise reduction, and only if the noise is audible at real playback level.
  - Use EQ, de-essing or spectral repair for a named problem, and stop when "transients, air, consonants or ambience start disappearing".
  - Muddy or dull vocals are a masking or mix problem, not a noise problem.
  - "Always compare the separated stem with the original mix."

  — [Jack Righteous: Reduce AI Music Noise](https://jackrighteous.com/en-gb/blogs/guides-using-suno-ai-music-creation/reduce-ai-music-noise-fix-shimmer-hiss-in-suno-ai)
- **[Vendor - RoEx, Suno-focused]** Common problems:
  - Muddy low end, with bass, kick and low-mids sharing a range.
  - Vocal harshness at 3-6 kHz and brittle guitars.
  - Poor left/centre/right placement.
  - Low integrated loudness and uneven sections.
  - Incoherent phase between stems, so low end cancels and thins in mono.

  — [RoEx: Suno stems sound bad](https://www.roexaudio.com/blog/suno-stems-sound-bad-here-is-why-and-how-to-fix-them)

### Cited Findings - stems vs stereo mastering
- **[Vendor - RoEx]** Mastering "makes the muddy low end louder and slightly more polished" but cannot separate kick from bass, reposition elements or fix phase. Stem-level mixing (EQ carving, compression, panning, space) before mastering is the better route. Note that this is a vendor selling a stem-mix tool. — [RoEx](https://www.roexaudio.com/blog/suno-stems-sound-bad-here-is-why-and-how-to-fix-them)
- **[Creator guide]** Stem separation "can add swirls, missing transients, bleed, or hollow texture", so A/B the stem against the original mix. — [Jack Righteous](https://jackrighteous.com/en-gb/blogs/guides-using-suno-ai-music-creation/reduce-ai-music-noise-fix-shimmer-hiss-in-suno-ai)

### Cited Findings - loudness targets
- **[Official - Spotify]** Normalization and peak guidance:
  - Spotify normalizes to "-14 dB LUFS, according to the ITU 1770 standard", applying gain at playback.
  - Keep true peak ≤ -1 dBTP; if the master is louder than -14 LUFS integrated, keep TP below -2 dBTP.
  - It leaves 1 dB headroom for lossy encodes. Example: a -20 LUFS / -5 dBTP track is raised only to -16 LUFS.
  - User levels are Loud -11, Normal -14 and Quiet -19 LUFS. The limiter (-1 dB, 5 ms attack, 100 ms decay) runs only on Loud.
  - Albums are normalized as a unit, shuffled tracks individually. The web player and third-party devices do not normalize.

  — [Spotify for Artists: Loudness normalization](https://support.spotify.com/ca-en/artists/article/loudness-normalization/)
- **[Secondary - not official]** Apple Music Sound Check reportedly targets -16 LUFS. — [Production Expert](https://www.production-expert.com/production-expert-1/apple-choose-16lufs-loudness-level-for-apple-music-heres-why?format=amp); [MeterPlugs](https://www.meterplugs.com/blog/2022/03/23/apple-switch-to-lufs.html)
- **[Secondary - conflicting]** YouTube is commonly cited at about -14 LUFS. Sources disagree on whether YouTube only turns loud tracks down or also turns quiet ones up, and YouTube publishes no official number. — [Mastering The Mix](https://www.masteringthemix.com/blogs/learn/76296773-mastering-audio-for-soundcloud-itunes-spotify-and-youtube); [Production Advice: no LUFS targets](https://productionadvice.co.uk/no-lufs-targets/)

### Cited Findings - ffmpeg
- **Two-pass loudnorm [community tutorial]:**
  - Pass 1: `-af loudnorm=I=-16:TP=-1.5:LRA=11:print_format=json -f null -`.
  - Pass 2: feed back `measured_I`, `measured_TP`, `measured_LRA`, `measured_thresh` and `offset` (= `target_offset`) with `linear=true`.
  - Verify with `-af ebur128`.
  - "loudnorm resamples internally to 192 kHz", so set `-ar 48000` (or the source rate) explicitly.
  - Single-pass loudnorm uses dynamic processing and can "pump".

  — [dev.to: Two-pass loudnorm the right way](https://dev.to/masonwritescode/two-pass-loudness-normalization-with-ffmpeg-loudnorm-the-right-way-1nm3)
- **Silent fallback [community/mailing list]:** Loudnorm can silently fall back to dynamic mode even with `linear=true`, so check `normalization_type` in the pass-2 output. Fallback happens when the target LRA is lower than the source LRA or the targets sit too far from the measured values (e.g. TP headroom). `ffmpeg-normalize` automates the two passes and handles these edge cases. — [FFmpeg-user list: loudnorm linear](https://ffmpeg.org/pipermail/ffmpeg-user/2022-March/054425.html); [dev.to: ffmpeg loudnorm guide](https://dev.to/javidjamae/ffmpeg-loudnorm-filter-ebu-r128-loudness-normalization-guide-15d4); [ffmpeg-normalize](https://docsearch.algolia.com/mcp/docs/repo/slhck/ffmpeg-normalize)
- **Other relevant ffmpeg filters [Official ffmpeg docs]:**
  - `acompressor` (threshold, ratio, attack, release, makeup, knee, detection peak/rms, mix).
  - `adeclick` (window, overlap, threshold).
  - `afftdn` FFT denoiser (noise_reduction default 12 dB, noise_floor, track_noise, gain_smooth to reduce musical-noise artifacts).
  - The docs also contain `deesser`, `highpass`, `equalizer`, `alimiter` and `loudnorm` sections, whose option details I did not retrieve.

  — [FFmpeg Filters Documentation](https://ffmpeg.org/ffmpeg-filters.html)

### Inferences (proposed chain; synthesis, not from one source)
1. **Source triage (ACE-Step):** batch 4-8 takes at a fixed caption and pick by ear. Repaint any bad 3-90 s section instead of fixing it in mastering. Follows the "fix at source" advice (Jack Righteous) and official repaint.
2. **Separate (Graph B):** Mel-Band RoFormer vocal + Demucs instrumental stems. A/B each stem against the original mix; if a stem sounds hollow or swirly, fall back to the stereo mix for that element.
3. **Stem mix in MorningDAW** (keep everything WAV):
   - **Vocal:** high-pass about 80-100 Hz, dynamic cut or de-ess around 3-6 kHz (RoEx harshness band) and 5-8 kHz sibilance, light compression, then plate or spring reverb on a send. Genre rule: dry and close, reverb for distance (Melodigging).
   - **Bass/drums:** carve kick and bass apart; replacing them with MIDI-rendered real instruments (the repo's Rhythm/Melody-to-MIDI step) addresses the muddy and phase problems that RoEx says mastering cannot fix.
   - **Other/guitars:** gentle high-shelf or low-pass cut in the 10-14 kHz shimmer band (MasterForge), then subtle saturation to add warmth back.
   - **Stereo:** check mono compatibility (RoEx phase warning).
4. **Master bus:** gentle glue compression, subtle tape-style saturation (genre: weathered), a broad tilt EQ, then a true-peak limiter at -1.0 dBTP (or -2 dBTP if pushing above -14 LUFS).
5. **Loudness:** target about -14 LUFS integrated for Spotify and YouTube. Dark country is dynamic, so -14 to -16 is reasonable, and Apple normalizes to -16 anyway. Use two-pass `loudnorm` with `linear=true` and `-ar 48000`, verify `normalization_type: linear`, re-measure with `ebur128`, and keep the 24-bit WAV master. Encode MP3/AAC only at the release step (the repo forbids lossy intermediates).

### Gaps
- No official Apple Music or YouTube loudness documentation was retrieved; those figures are secondary.
- I found no measured study of whether stem remixing beats stereo mastering for ACE-Step (or any AI) output. The evidence is vendor or anecdotal.
- No ACE-Step-specific artifact characterisation was found (e.g. whether its 48 kHz VAE shows the same 6-14 kHz shimmer as Suno).
- The ffmpeg `deesser`, `alimiter`, `highpass` and `equalizer` option details were not retrieved and need checking in the docs.
- No iZotope, Sound on Sound or Mixonline AI-specific mastering articles were fetched.

## Q5. Blending AI generations with real recorded parts

### Takeaway
The common advice is to separate the AI track into stems, then replace or layer the weakest parts (often drums, bass, acoustic guitar, or the vocal) with real or MIDI instruments. This addresses problems that mastering cannot fix (low-end clarity, phase, placement). The evidence is vendor or creator advice, not independent testing.

### Cited Findings
- **[Vendor - Soundverse]** Stem separation into lead vocals, harmony vocals, acoustic guitar, steel guitar, bass and drums gives "flexibility to isolate, modify, or completely replace specific parts". The guide also advises layering acoustic guitars or real vocals over AI generations for an organic, hybrid sound. — [Soundverse: Country songs with AI](https://www.soundverse.ai/blog/article/generate-heartfelt-country-songs-and-perfect-every-note-with-soundverse-ai-studio)
- **[Vendor - RoEx]** Stem-level mixing fixes low-end crowding, phase and placement that stereo mastering cannot. — [RoEx](https://www.roexaudio.com/blog/suno-stems-sound-bad-here-is-why-and-how-to-fix-them)
- **[Creator guide]** Use "stem replacement when the problem is confined to one section or instrument". — [Jack Righteous: Reduce AI Music Noise](https://jackrighteous.com/en-gb/blogs/guides-using-suno-ai-music-creation/reduce-ai-music-noise-fix-shimmer-hiss-in-suno-ai)
- **[Official ACE-Step]** Cover mode keeps melody, chords and orchestration from source audio while changing style. Reference audio steers timbre and mixing style. A creator could feed a real recorded guitar demo as the source to get an AI arrangement built around it. — [ACE-Step 1.5 Tutorial](https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- **[Official ACE-Step paper]** "users can train a LoRA from just a few songs to capture their own style", a route to a consistent house sound. — [ACE-Step 1.5 paper](https://arxiv.org/html/2602.00744v1)

### Inferences
- For this genre the most cost-effective real parts are probably:
  - one real or high-quality-sampled acoustic guitar, double-tracked and panned;
  - a real or MIDI upright bass replacing the separated bass;
  - brushed drums rebuilt from Rhythm-to-MIDI.

  The sparse, dry aesthetic means fewer parts carry the record, so each replaced part gets more audible.
- A "tic-tac" muted baritone doubling the bass line ([Wikipedia](https://wikipedia.com/wiki/Tic-tac_bass)) is a simple, genre-authentic overdub that also firms up an AI bass stem.
- Reference-audio conditioning with a dry, close-miked solo acoustic track could steer ACE-Step toward the Cash-style living-room timbre. This is untested.

### Gaps
- No independent or controlled evidence shows that hybrid overdubs measurably raise listener-perceived quality.
- No community case studies of ACE-Step plus real-instrument hybrids were found.
- I found no guidance on the time-alignment, tempo-drift or tuning issues that come up when overdubbing onto AI audio. ACE-Step treats BPM as "guidance", so grid-locking in the DAW may be needed.
