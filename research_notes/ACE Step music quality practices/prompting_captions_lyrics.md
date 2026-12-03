# Prompting ACE-Step 1.5: Captions (Tags) and Lyrics for Best Musical Quality

Scope: ACE-Step 1.5 (2B DiT + 5 Hz Qwen3-based LM planner, released Jan 2026), driven through ComfyUI's native `TextEncodeAceStepAudio1.5` node. Anything that applies only to ACE-Step v1 (3.5B) or to the 1.5 XL (4B) variant is labeled. "Official" = ACE-Step team docs/code/paper or ComfyUI's own code/docs/template. "Community" = third-party guides, forum posts, vendor blogs.

Primary-data note: I downloaded all 200 official `examples/text2music/*.json` files from the ACE-Step 1.5 repo ([examples folder](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)) and computed statistics on them (caption length/style, tag usage, lyric density). Those statistics are my own counts of official files, cited to the folder; the conclusions drawn from them are in the Inferences sections.

---

## 1. Caption/tag format, length, ordering, and whether the LM rewrites the caption

### Takeaway
Officially, format "doesn't significantly affect" quality (tags or prose both work), but every official example caption is a 1-4 sentence natural-language paragraph (avg ~312 characters, max 512 allowed), and in ComfyUI there is NO caption rewriting: the node passes your caption verbatim to the LM and DiT and builds the `<think>` block directly from your bpm/duration/key/timesig widgets. So in ComfyUI you must write the "rewritten-quality" caption yourself.

### Cited Findings
- Official tutorial: the model was "trained to be compatible with various formats, ensuring text format doesn't significantly affect model performance"; simple style words, comma-separated tags, and natural-language descriptions all work. — [ACE-Step 1.5 Tutorial (official)](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official tutorial lists nine caption dimensions: Style/Genre, Emotion/Atmosphere, Instruments, Timbre Texture (warm, crisp, airy, punchy), Era Reference ("80s synth-pop"), Production Style (lo-fi, live recording, bedroom pop), Vocal Characteristics (female vocal, breathy, falsetto), Speed/Rhythm (slow tempo, groovy, laid-back), Structure Hints (building intro, fade-out ending). — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official: "sad piano ballad with female breathy vocal" is better than "a sad song"; specificity is a dial (fewer details = more model freedom, more details = more control); artist/era references like "reminiscent of Bon Iver" are suggested. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official: do NOT put tempo, BPM, or key in the caption; use the metadata parameters. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md) (Contradicted by community vendor deAPI, which says to put BPM in both tags and the bpm parameter — [deAPI blog](https://deapi.ai/blog/ace-step-1-5-prompting-guide-how-to-write-tags-structure-lyrics-and-generate-better-music). Prefer the official guidance.)
- Official: conflicting styles should be resolved either by repetition of the wanted element or by turning the conflict into a time evolution ("Start with soft strings, middle becomes noisy dynamic metal rock, end turns to hip-hop"). — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official API: caption max length 512 characters; lyrics max 4096 characters; best practice "be specific and include mood and genre"; avoid vague ("good music") or contradictory ("fast slow music") prompts. Official example captions are short prose: "melancholic indie folk with acoustic guitar and soft vocals", "jazz trio with piano, upright bass, and brush drums". — [INFERENCE.md (official)](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- Training data: captions were produced by ACE-Captioner (Qwen2.5-Omni fine-tuned on a 5M-sample Gemini 2.5 Pro "Golden Set", then GRPO-refined) over a 27M-sample corpus; Qwen3-30B-A3B rewrote queries for variety "ranging from single-style keywords to summarized descriptions". — [ACE-Step 1.5 technical report, arXiv 2602.00744](https://arxiv.org/html/2602.00744v1)
- My count of the 200 official text2music examples: 200/200 captions are prose sentences (0 are pure comma-tag lists); caption length min 154 / avg 312 / max 724 characters, avg ~46 words; all 52 English captions start "A ..."/"An ..." and follow the pattern [mood + genre] -> [instruments] -> [vocal description] -> [production/atmosphere]. — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Verbatim official example (example_55, country): "A heartfelt country ballad with warm acoustic guitar fingerpicking, pedal steel guitar, and sincere male vocals. The production features gentle fiddle accents, soft brushed drums, and rich harmonies that evoke wide open spaces and honest emotion." (bpm 72, 238 s, G major, 4) — [example_55.json](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/examples/text2music/example_55.json)
- Verbatim official example (example_91): "A gritty Southern rock track with slide guitar, Hammond organ, and gravelly male vocals. Features driving drums, bluesy guitar solos, and a swampy groove that captures the spirit of the American South." (105 bpm, E major) — [example_91.json](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/examples/text2music/example_91.json)
- ComfyUI's own ACE-Step 1.5 template uses a prose caption: "Neo-Soul: A warm, organic neo-soul track dripping with live instrumentation and effortless groove. A live drummer plays a loose, hip-hop influenced pocket..." — [ComfyUI template audio_ace_step_1_5_checkpoint.json](https://github.com/Comfy-Org/workflow_templates/blob/main/templates/audio_ace_step_1_5_checkpoint.json)
- Official pipeline (Gradio/Python API) has LM caption rewriting: README "Query Rewriting: Auto LM expansion of tags and lyrics"; `use_cot_caption` (default True) "refines the user's caption using LM reasoning"; `thinking` (default True) enables LM CoT for metadata and codes; the paper describes "Refiner Mode, where the LM standardizes and optimizes stylized or raw user inputs" and "Planner Mode" that turns vague prompts into structural blueprints. — [README](https://github.com/ace-step/ACE-Step-1.5); [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md); [arXiv](https://arxiv.org/html/2602.00744v1)
- Official repo instruction strings include LM "rewrite": "Format the user's input into a more detailed and specific musical description:" and "inspired": "Expand the user's input into a more detailed and specific musical description:". — [constants.py](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/acestep/constants.py)
- Official tutorial caveat: with thinking enabled the LM has "weaker caption generalization than DiT", so unusual prompts yield fewer pleasant surprises. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- ComfyUI implementation (code): the LM prompt is `# Caption\n{caption}\n\n# Lyric\n{lyrics}` followed by an assistant turn containing a `<think>` block; that `<think>` block is NOT LM-generated — `_metas_to_cot` builds it as YAML directly from the user's bpm, duration, keyscale, timesignature (language is not in it; it goes into the lyric encoder prompt as `# Languages`). The caption goes in verbatim; no rewrite step exists. — [ComfyUI comfy/text_encoders/ace15.py](https://github.com/comfyanonymous/ComfyUI/blob/master/comfy/text_encoders/ace15.py)
- ComfyUI node docs describe `generate_audio_codes` only as "Enable the LLM that generates audio codes. This can be slow but will increase the quality of the generated audio. Turn this off if you are giving the model an audio reference." No caption rewriting is mentioned. — [docs.comfy.org TextEncodeAceStepAudio1.5](https://docs.comfy.org/built-in-nodes/TextEncodeAceStepAudio1.5)
- Community (deAPI, vendor, no test method stated): 5-12 tag keywords is strong, >15 dilute each other; order matters less than specificity; suggested order genre -> mood -> 2-3 instruments -> vocal type -> production. — [deAPI blog](https://deapi.ai/blog/ace-step-1-5-prompting-guide-how-to-write-tags-structure-lyrics-and-generate-better-music)
- Community (HN post by a user): treat tags as global control, "Being specific here matters a lot more than being poetic." — [Hacker News](https://news.ycombinator.com/item?id=46948483)
- ACE-Step v1 ONLY: the v1 ComfyUI workflow (`TextEncodeAceStepAudio`, not the 1.5 node) used short comma-separated tags and its tutorial example is swapping a male-voice tag for a female-voice tag. — [docs.comfy.org ACE-Step v1 tutorial](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1)

### Inferences
- Because ComfyUI skips the CoT caption rewrite that the official pipeline runs by default, the closest in-distribution input is a caption written in ACE-Captioner's own style: 2-4 English sentences, 250-500 characters, ordered genre/mood -> instruments -> vocal -> production/atmosphere. Comma tags still work (official), but prose mirrors what the model was conditioned on in the shipped examples.
- Ordering is not documented as mattering; the de-facto order in 100% of official examples is "A [mood] [genre] [track/ballad] with [instrument], [instrument], and [vocal]. The production features ... that evoke [atmosphere]." Adopting that template is the lowest-risk choice.
- Stay under 512 characters (official API cap); the ComfyUI node itself does not enforce this, but longer than the trained/caption-cap range is out of distribution.
- Example caption for this project, derived from the official country/Southern-rock/post-punk examples (untested): "A dark, brooding country ballad with Southern Gothic atmosphere, built on fingerpicked acoustic guitar, mournful pedal steel guitar, and a sparse upright bass. A deep male baritone vocal delivers the story with a weathered, slightly gravelly tone. The production is sparse and organic, with soft brushed drums, distant fiddle swells, and a haunting, lonesome mood." (~390 chars)

### Gaps
- No official statement on whether caption word order affects results; no ablation of prose vs tags published.
- No official statistic on caption length distribution in the 27M training set (only the 200 example files).

---

## 2. Vocabulary: what ACE-Step knows; niche labels like "dark country" / "Southern Gothic"

### Takeaway
ACE-Step 1.5 claims "over 2,000 musical styles" in its captioner and "1000+ instruments and styles", and official examples already use "country ballad", "country-folk", "Americana", "Southern rock", "blues rock", "gothic rock", "post-punk", "indie folk", pedal steel, fiddle, banjo, mandolin, slide guitar, harmonica, Hammond organ, upright bass, "gravelly"/"raspy"/"baritone" vocals. No published tag list exists; niche compound labels should be anchored with these known genres plus concrete instruments.

### Cited Findings
- Paper: captioning pipeline covers "over 2,000 musical styles and 50+ languages"; objective test set spans 20 styles; no tag vocabulary statistics published. — [arXiv 2602.00744](https://arxiv.org/html/2602.00744v1)
- README model card: "1000+ instruments and styles with fine-grained timbre description." — [README](https://github.com/ace-step/ACE-Step-1.5)
- Roots-genre vocabulary found in official example captions (my grep of 200 files): "heartfelt country ballad ... pedal steel guitar ... gentle fiddle accents, soft brushed drums" (example_55); "classic country-folk ballad ... warm, earnest male vocal with a gentle twang ... plaintive harmonica" (example_31); "warm Americana track with pedal steel guitar, acoustic strumming, and heartfelt male-female harmonies ... fiddle accents, upright bass" (example_88); "gritty Southern rock ... slide guitar, Hammond organ, and gravelly male vocals ... swampy groove" (example_91); "gritty blues rock ... raspy male vocals ... vintage tube amp warmth ... driving shuffle beat" (example_56); "classic blues-rock ... lead male vocal is smooth and soulful with a touch of rasp" (example_37); "driving indie folk anthem with stomping drums, banjo ... mandolin accents" (example_77); "melancholic post-punk ... brooding baritone vocals ... dark atmospheric production style" (example_87); "dramatic German gothic rock ... dark atmospheric guitars" (example_188); "melancholic acoustic folk song with fingerpicked guitar, gentle cello ... harmonium drones" (example_59). — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Community (deAPI): avoid stacking niche genres; use "one primary genre plus one modifier"; lists "indie folk, bluegrass, bossa nova, americana, sea shanty" as acoustic tags; "muddy" niche-genre output was their reported symptom. — [deAPI blog](https://deapi.ai/blog/ace-step-1-5-prompting-guide-how-to-write-tags-structure-lyrics-and-generate-better-music)
- Official: "Models are not good at resolving conflicts"; conflicting style words degrade output. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Community anecdote (GitHub discussion replies): users report Turbo/Base "can't handle guitar music" well for metal/punk prompts, and punk/heavy rock come out "poppy-rock sounding". — [GitHub Discussion #235](https://github.com/ace-step/ACE-Step-1.5/discussions/235)
- Community (HN): one commenter found ACE-Step's musicality well below Suno; not genre-specific. — [Hacker News](https://news.ycombinator.com/item?id=46948483)
- Paper: style alignment 39.1 vs Suno-v5 46.8 (lyric alignment 26.3 vs 34.2) — ACE-Step 1.5 follows style text less precisely than top commercial models. — [arXiv 2602.00744](https://arxiv.org/html/2602.00744v1)

### Inferences
- "Dark country" and "Southern Gothic" do not appear in any official example; "country ballad", "country-folk", "Americana", "Southern rock", "blues rock", "gothic rock" and "dark atmospheric" do. Best practice: lead with a well-attested anchor genre ("country ballad", "Americana", "blues rock", "country-folk"), add at most one niche modifier ("Southern Gothic atmosphere", "Appalachian"), and carry the darkness via mood words (brooding, haunting, melancholic, ominous) and instruments (pedal steel, fiddle, banjo, slide/resonator guitar, harmonica, upright bass, harmonium/organ drones) that appear in official captions.
- Since style adherence is weaker than Suno's, redundancy helps: repeat the core genre concept once in a second sentence (the official "repetition resolves conflict" tip).
- Heavy/distorted guitar genres are reported (anecdotally) to drift poppy; for outlaw/Southern-rock songs keep the caption grounded in blues-rock/Southern-rock vocabulary that appears in official examples.

### Gaps
- No published tag list, tag frequency table, or genre-performance breakdown for 1.5 was found.
- No source tested "Southern Gothic", "dark country", "Appalachian", "murder ballad", or "outlaw country" directly.

---

## 3. Production cues ("dry vocals, minimal reverb") and vocal descriptors

### Takeaway
Official guidance treats production style and timbre as normal caption dimensions ("live recording", "lo-fi", "warm", "crisp"), and official examples routinely include production sentences. No source tested whether "dry vocals, minimal reverb" hurts genre fidelity. Vocal descriptors belong in the caption (gender + register + texture); delivery changes per section can go in lyric tags.

### Cited Findings
- Official caption dimensions include Timbre Texture (warm, crisp, airy, punchy), Production Style (lo-fi, live recording, bedroom pop), Vocal Characteristics (female vocal, breathy, falsetto). — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official examples phrase production as atmosphere, not mix engineering: "The production is clean and direct, focusing on the storytelling and the sincere vocal performance" (example_31); "The production is intimate and organic" (example_101); "vintage tube amp warmth" (example_56). No official example uses "dry vocals" or "no reverb". — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Vocal phrasing in official captions: "warm, earnest male vocal with a gentle twang", "gravelly male vocals", "raspy male vocals", "brooding baritone vocals", "intimate female vocals", "heartfelt male-female harmonies", "smooth and soulful with a touch of rasp". My count over 52 English examples: "baritone" 1, raspy/gravelly/gritty 2, "twang" 1. — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Official lyric-side vocal tags: `[raspy vocal]`, `[whispered]`, `[falsetto]`, `[powerful belting]`, `[spoken word]`, `[harmonies]`, `[call and response]`, `[ad-lib]`; energy/emotion tags `[high energy]`, `[low energy]`, `[building energy]`, `[explosive]`, `[melancholic]`. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md); [aTrapDeer copy of tutorial](https://huggingface.co/aTrapDeer/ace-step15-endpoint/blob/main/docs/Tutorial.md)
- Official: caption and lyric vocal descriptions must agree (e.g., don't mix a violin-solo caption with an electric-guitar-solo tag). — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Community (GitHub "Musician's Guide", community author): put vocal type in caption ("gravelly male vocals"), delivery in tags (`[Verse - whispered]`). — [GitHub Discussion #235](https://github.com/ace-step/ACE-Step-1.5/discussions/235)
- Community (Scenario help center, per search snippet): if the requested vocal gender is not honored, reroll or strengthen the vocal descriptors. — [Scenario help](https://help.scenario.com/articles/2070476460-ace-step-1-5-audio-models-the-essentials)
- Community (deAPI): if vocals are buried, name specific instruments in the caption (their troubleshooting). — via [search summary of deAPI/other guides](https://deapi.ai/blog/ace-step-1-5-prompting-guide-how-to-write-tags-structure-lyrics-and-generate-better-music)
- Community (Graydient, XL-focused manual): example descriptors "powerful male baritone", "intimate center vocal", "female ethereal vocals". (Applies to XL 4B; not verified for 2B.) — [Graydient ACE-Step 1.5 XL manual](https://docs.google.com/presentation/d/1PjlqimpO2XUxUwTj8BbDNZV4y4hIRCow/htmlpresent)

### Inferences
- Use a full vocal phrase, once, in its own sentence: "A deep male baritone vocal with a weathered, gravelly tone" / "A low, smoky female alto vocal with a plaintive, slightly husky tone". Gender word + register word + 1-2 texture words mirrors official phrasing.
- Express "dry vocals" in the in-distribution way ("intimate, close-mic'd vocal", "sparse and organic production", "clean and direct production") rather than mix-engineering negations; negations like "no reverb" are not in the example corpus and text encoders often handle negation poorly. This is unverified; A/B with a fixed seed.
- Keep vocal descriptors consistent between caption and any `[Verse - ...]` tags (official consistency rule).

### Gaps
- No test of "dry vocals, minimal reverb" vs. genre fidelity in any source.
- "Alto" does not appear in any official example caption found; its effectiveness is unknown (female + low/husky/smoky phrasing is the closest attested pattern).

---

## 4. Lyrics formatting: recognized structure tags, descriptive tags, instrumental sections, fully instrumental tracks

### Takeaway
Bracketed section tags, optionally with a hyphenated descriptor (`[Chorus - anthemic]`, `[Intro - Acoustic Guitar]`, `[Instrumental Break - Harmonica Solo]`), are officially recommended and dominate the official examples. Instrumental passages = a tag line with no lyric text beneath it. Fully instrumental = `[Instrumental]` alone (the official API also has an `instrumental` flag that ComfyUI lacks). Keep descriptors short; long tag text can be sung.

### Cited Findings
- Official tag families: structure `[Intro] [Verse] [Pre-Chorus] [Chorus] [Bridge] [Outro]`; dynamic `[Build] [Drop] [Breakdown]`; instrumental `[Instrumental] [Guitar Solo] [Piano Interlude]`; special `[Fade Out] [Silence]`. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official: hyphen descriptors like `[Chorus - anthemic]` "work better than writing `[Chorus]` alone"; "Keep structure tags concise; put complex style descriptions in Caption"; stacking many descriptors risks the model singing the tag text. Separate sections with blank lines. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official: UPPERCASE = stronger intensity (shouted); parentheses = background vocals/harmonies; vowel extension ("Feeeling") is unstable, use cautiously. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official: instrumental music via `[Instrumental]` alone, or tagged sections like `[Intro - ambient]`, `[Main Theme - piano]`, `[Outro - fade out]`. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official API: "Use '[Instrumental]' for instrumental tracks"; `instrumental=True` generates instrumental "regardless of lyrics". — [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- Tag frequency in the 200 official examples (my count, numbers stripped): [Verse] 473, [Chorus] 390, [Intro] 196, [Outro] 190, [Bridge] 125, [Pre-Chorus] 109, [Instrumental Break] 34 (+ many "[Instrumental Break - X Solo/Melody]" variants), [Guitar Solo] 16, [Build] 14, [Final Chorus] 14, [Drop] 14, [Hook] 10, [Breakdown] 8, [Outro Chorus] 5, plus ending tags (see section 5) and duet tags `[Chorus: Duet]`, `[Bridge - Both]`. — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Official examples use descriptive tags with instrument names exactly like this project needs, e.g. example_31 (country-folk): `[Intro - Acoustic Guitar]`, `[Instrumental Break - Harmonica Solo]`, `[Instrumental Break - Acoustic Guitar]`, `[Outro - Harmonica and Guitar]`, `[Final guitar strum]`; example_37 (blues-rock): `[Extended Guitar Solo and Outro]`, `[Song fades out]`. — [example_31.json](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/examples/text2music/example_31.json); [example_37.json](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/examples/text2music/example_37.json)
- Official examples contain 0 lines with parenthesized backing vocals (my count), although the tutorial documents the convention. — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- ComfyUI passes lyrics as `lyrics.strip()` with no parsing; tags are interpreted only by the model. — [ComfyUI ace15.py](https://github.com/comfyanonymous/ComfyUI/blob/master/comfy/text_encoders/ace15.py)
- ComfyUI's template lyrics use descriptive tags `[Intro - Guitar Riff & Drums]` and `[Outro - Guitar Riff & Final Chord]` with ad-lib text lines ("mm…", "no rush…"). — [ComfyUI template](https://github.com/Comfy-Org/workflow_templates/blob/main/templates/audio_ace_step_1_5_checkpoint.json)
- `[inst]`: listed by community sources (deAPI: lowercase markers incl. `inst`; Graydient: `[inst]` = "Instrumental section"), NOT mentioned in the official 1.5 tutorial and absent from the 200 official examples. — [deAPI](https://deapi.ai/blog/ace-step-1-5-prompting-guide-how-to-write-tags-structure-lyrics-and-generate-better-music); [Graydient deck](https://docs.google.com/presentation/d/1PjlqimpO2XUxUwTj8BbDNZV4y4hIRCow/htmlpresent)
- Community (deAPI): an empty `[chorus]` produced silence for them; write chorus lyrics or relabel as instrumental. For instrumental-only: empty lyrics + "instrumental" in tags, or markers with no text; don't combine vocal tags with empty lyrics. — [deAPI](https://deapi.ai/blog/ace-step-1-5-prompting-guide-how-to-write-tags-structure-lyrics-and-generate-better-music)
- Community (GitHub Musician's Guide): a tag skeleton alone gives the model an energy/dynamics roadmap; intros are usually instrumental. — [Discussion #235](https://github.com/ace-step/ACE-Step-1.5/discussions/235)
- Community (HN): clear section labels push the model "toward 'song form' instead of a continuous loop". — [Hacker News](https://news.ycombinator.com/item?id=46948483)

### Inferences
- Adopt the official-example tag vocabulary verbatim: `[Intro - <instrument>]`, `[Verse 1]`, `[Pre-Chorus]`, `[Chorus]`, `[Instrumental Break - <Instrument> Solo]`, `[Bridge]`, `[Final Chorus]`, `[Outro - <instruments>]`, then a one-line ending tag. Prefer `[Instrumental Break - Fiddle Solo]` / `[Guitar Solo]` over `[inst]` (in-distribution vs. community-only).
- Descriptors: 1-4 words, instrument or delivery only (e.g., `[Verse 2 - whispered]`, `[Chorus - layered harmonies]`); put genre/mood prose in the caption.
- For duets, label the singer per section (`[Chorus: Duet]`, `[Bridge - Both]` are attested), and describe "male-female harmonies" in the caption.
- Fully instrumental tracks in ComfyUI: lyrics = `[Instrumental]` (or a tag-only skeleton) and caption without vocal words; there is no `instrumental` flag in the ComfyUI node.

### Gaps
- No official list of every tag the model "recognizes"; recognition is learned from transcriber labels, so any short descriptive tag is plausible but unverified.
- No source tested whether `[Guitar Solo]` reliably yields a solo vs. `[Instrumental Break - Guitar Solo]`.

---

## 5. Lyric density vs. duration; avoiding rushed/truncated lyrics; ending shortly after the last lyric

### Takeaway
In ComfyUI the LM is forced to plan audio codes for the full `duration` (5 codes/s, EOS disallowed until that count), so the song is always laid out to fill the whole window: too long -> vamping/extended outro, too short -> rushed or cut lyrics. Official examples are sparse: median ~9 s of song per lyric line (~3.8 bars per line), ~25 lines in ~3.5 min, 6-10 syllables/line, ending with `[Outro - ...]` plus a short terminal tag such as `[Final guitar strum]`, `[Song ends abruptly]`, or `[Song fades out]`.

### Cited Findings
- ComfyUI code: `duration = math.ceil(duration)`; `tokens_duration = duration * 5` (5 Hz codes); `min_tokens` and `max_tokens` both default to that value; EOS is only allowed after `min_tokens < step`. Default duration 120 s; if missing in metas, `"30 seconds"`. — [ComfyUI ace15.py](https://github.com/comfyanonymous/ComfyUI/blob/master/comfy/text_encoders/ace15.py)
- Official API: `duration` default -1; if `<= 0 or None` the model "chooses the length based on lyrics length"; with lyrics, leaving -1 (auto) is recommended; instrumentals 30-180 s; max 600 s. — [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md). (ComfyUI's node has no auto-duration option; its duration range is 0-2000 with default 120 — [docs.comfy.org node](https://docs.comfy.org/built-in-nodes/TextEncodeAceStepAudio1.5).)
- Official: 30-60 s and 2-4 min durations are "stable"; very long generations "may have repetition or structure issues". — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official: "6-10 syllables per line usually works best"; lines in the same position should stay within ±1-2 syllables; red flags include "no breathing room" (lines too long), adjective stacking, rhyme chaos, blurred section boundaries, mixed metaphors ("Stick to one core metaphor per song"). — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Community (deAPI): 4-8 syllables per line; 12+ "fractures vocal rhythm". — [deAPI](https://deapi.ai/blog/ace-step-1-5-prompting-guide-how-to-write-tags-structure-lyrics-and-generate-better-music)
- My density statistics over the 52 English official examples (lyric lines = non-tag non-empty lines; syllables estimated by vowel groups): durations 153-240 s, BPM 65-200; avg 25 lyric lines per song; avg ~7.1 syllables/line; whole-song average ~0.83 syllables/second; seconds per lyric line median 9.0 (min 3.9, max 13.3); bars per lyric line median 3.8 (IQR 3.4-4.6), counting intros/solos/outros in the total. — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Concrete official example: example_55 country ballad, 72 bpm, 238 s, 27 lyric lines (Intro, Verse 1, Verse 2, Chorus, Verse 3, Chorus, Bridge, Outro Chorus). Example_31 country-folk, 202 s, 24 lines with two instrumental breaks. — [example_55.json](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/examples/text2music/example_55.json); [example_31.json](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/examples/text2music/example_31.json)
- Contrast: ComfyUI's own template packs roughly 60 lyric lines plus ad-libs into a 120 s duration (≈2 s per line), with bpm widget 190. — [ComfyUI template](https://github.com/Comfy-Org/workflow_templates/blob/main/templates/audio_ace_step_1_5_checkpoint.json)
- Ending tags found in official examples after the last section (my count): `[Song ends abruptly]` 4, `[abrupt silence]` 4, `[Song fades out]` 4, `[Music fades out]` 3, `[Instrumental fades out]` 5, `[Final chord fades out]` 2, `[Final chord]` 1, `[Final guitar strum]` 1, `[Final guitar chord and fade out]` 1, `[Outro - Full Band Crescendo and Final Chord]` 1. Example_01 ends `[Outro - Instrumental with Synth Brass Melody]` then `[Song ends abruptly]`; example_46 ends `[Outro - Guitar Riff and Drums]` then `[abrupt silence]`. — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Official tutorial lists `[Fade Out]` and `[Silence]` as special tags and "fade-out ending" as a caption structure hint; it gives no further ending guidance. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Community (Graydient, XL): `[outro]` / `[post-outro]` = "Extended outros"; avoid durations < 45 s; 90-180 s "Optimal" for full songs (XL). — [Graydient deck](https://docs.google.com/presentation/d/1PjlqimpO2XUxUwTj8BbDNZV4y4hIRCow/htmlpresent)
- Community (Scenario): repaint can regenerate a track's ending at the same length (not available in native ComfyUI at launch per ComfyUI docs). — [Scenario help](https://help.scenario.com/articles/2070476460-ace-step-1-5-audio-models-the-essentials); [docs.comfy.org 1.5 tutorial](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1-5)
- Paper lists "precise lyric alignment" as future work (current limitation). — [arXiv 2602.00744](https://arxiv.org/html/2602.00744v1)

### Inferences
- Duration rule of thumb for this pipeline (derived from official example density, untested). The official medians (~9 s and ~3.8 bars per lyric line) are whole-song figures that already include intros, solos and outros. So, two ways to estimate:
  - Quick: duration_s ≈ lyric_lines × 8-9 s (for 65-110 bpm songs with an intro, one break and a short outro). 20 lines -> ~170-180 s; 25 lines -> ~210-225 s.
  - Bar-based: duration_s ≈ (sung_lines × 2 bars + intro/break/outro bars) × beats_per_bar × 60 / bpm, assuming ~2 bars per sung line of 6-10 syllables (an assumption, not a measured figure). Example: 24 lines at 76 bpm 4/4 -> 48 bars + 4 intro + 8 solo + 4 outro = 64 bars × 4 × 60/76 ≈ 202 s, which agrees with the quick estimate (24 × 8.5 ≈ 204 s). For 3/4 or 6/8 use beats_per_bar 3 or 6.
  - Always compute the value; never leave the 120 s default, which is far too short for a full lyric sheet at official density.
- Because the LM must fill exactly `duration`, the most reliable way to stop vamping is to make `duration` match the planned structure (lyrics + one short outro), then put an explicit terminal tag after `[Outro - ...]`: `[Final chord]`, `[Final guitar strum]`, or `[Song ends abruptly]` (all attested in official files). For fades use `[Song fades out]`. Trimming tails in post (the repo's `Set-SongEnd.ps1`) remains the safety net.
- Signs duration is too short for the lyric count: rushed delivery, skipped final chorus. Signs it is too long: repeated choruses beyond what was written, long instrumental vamp. Adjust duration first, then line count.
- Avoid writing an `[Outro]` with many lyric lines if you want a quick ending; official endings usually have 0-3 lines under the outro tag.

### Gaps
- No official formula for duration from lyrics; the auto-duration logic of the official LM (duration = -1) is not documented and is unavailable in ComfyUI.
- No source reports a controlled test of terminal tags (`[Song ends abruptly]`, `[Final chord]`) reducing tail length; the evidence is that they occur in the official example corpus.
- No GitHub issue or Reddit thread specifically about "song continues long after lyrics" was found.

---

## 6. BPM / key / time signature metadata adherence

### Takeaway
Metadata are "anchors, not commands": BPM may land a few BPM off, common keys (C, G, D, Am, Em) are stable while rare keys may shift, 4/4 is most reliable and 3/4 / 6/8 usually fine. In ComfyUI your values are injected directly into the LM's `<think>` block (the LM cannot override them in its CoT, but the audio may still deviate). Avoid caption/metadata contradictions.

### Cited Findings
- Official: BPM range 30-300; "Final result might be 118 or 122, not exactly 120"; extreme values may be unstable; common keys (C, G, D, Am, Em) stable, rare keys "may be ignored or shifted"; 4/4 most reliable, 3/4 and 6/8 usually fine, complex meters style-dependent; "slow ballad" caption with bpm=160 confuses the model. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official: for daily use "let LM auto-infer" metadata (thinking / `use_cot_metas`); disable thinking when you already have precise metadata. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md); [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- Official valid values: time signatures `[2, 3, 4, 6]`; keyscales = 7 notes × {'', '#', 'b', '♯', '♭'} × {major, minor}; BPM 30-300; duration 10-600. — [constants.py](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/acestep/constants.py)
- ComfyUI: `<think>` YAML is built from user bpm, duration, keyscale, timesignature (a "/4" suffix stripped); caption is not in it; language is not in it. ComfyUI BPM widget range 10-300 (below official 30 minimum). — [ComfyUI ace15.py](https://github.com/comfyanonymous/ComfyUI/blob/master/comfy/text_encoders/ace15.py); [docs.comfy.org node](https://docs.comfy.org/built-in-nodes/TextEncodeAceStepAudio1.5)
- Official example distribution: 183/200 in "4", 8 in "3", 9 in "2" (my count); a country-folk ballad is labeled bpm 200 (example_31) and a country ballad 72 (example_55), suggesting training labels sometimes count double-time. — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Official keys in roots examples: G major, A major, E major, E minor, A minor, D minor, G minor. — [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)

### Inferences
- Prefer common keys for reliability (E minor, A minor, D minor, G major, C major, D major); for dark songs E minor / A minor / D minor are both "stable" per the tutorial and attested in official roots examples.
- Use 4/4 by default; 3/4 for waltz-time ballads is acceptable ("usually fine") and attested in folk examples (example_59, example_175, example_182). The node's "6" option corresponds to 6/8.
- Keep caption tempo words consistent with the BPM widget (e.g., "slow, brooding" with 60-80 bpm); don't write BPM in the caption (official).
- Because ComfyUI forces your metas, a wrong BPM cannot be "corrected" by the LM; verify detected BPM/key in the DAW afterwards (MorningDAW grid lock) rather than trusting the label.

### Gaps
- No quantitative adherence measurement (e.g., % within ±2 BPM, key accuracy) published for 1.5.

---

## 7. Language setting, phonetics, repeated choruses, inference params, and known failure modes

### Takeaway
Set `language` = "en" for English lyrics (it feeds the lyric encoder as `# Languages`); English is among the strongest languages. Main failure modes: caption/lyric conflicts, overstuffed tags being sung, unbalanced syllable counts, long-duration repetition, unstable vowel stretching, and weaker style/lyric alignment than commercial models. Keep ComfyUI LM sampling near official defaults (cfg 2.0, temperature 0.85, top_p 0.9, top_k 0) and the Turbo DiT at 8 steps / cfg 1 / shift 3.

### Cited Findings
- ComfyUI lyric encoder prompt: `"# Languages\n{language}\n\n# Lyric\n{lyrics}"`. — [ComfyUI ace15.py](https://github.com/comfyanonymous/ComfyUI/blob/master/comfy/text_encoders/ace15.py)
- Official: `vocal_language` ISO 639-1; "LM usually auto-detects from lyrics"; Diffusers docs say vocal_language should match the lyrics' language (per search summary). — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md); [Diffusers ACE-Step docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)
- ComfyUI docs: strong support for English, Chinese, Japanese, Korean, Spanish, German, French, Portuguese, Italian, Russian; 50+ total. — [docs.comfy.org 1.5 tutorial](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1-5)
- Paper: for non-Roman scripts, 50% of training lyrics were converted to phonemic representations ("stochastic Romanization"); official examples show per-line `[zh]` tags with pinyin. — [arXiv](https://arxiv.org/html/2602.00744v1); [official examples](https://github.com/ACE-Music/ACE-Step-1.5/tree/main/examples/text2music)
- Official: vowel extensions sometimes ignored or mispronounced; uppercase = intensity. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official examples repeat full choruses verbatim (e.g., example_55 repeats its 5-line chorus twice, then a 3-line `[Outro Chorus]`), so written-out repeats are the norm; no "repeat x2" shorthand is used. — [example_55.json](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/examples/text2music/example_55.json)
- Official failure modes: conflicting caption/lyric descriptions; stacked tags sung as lyrics; extreme BPM/rare keys/complex meters; very long generations repeat or lose structure; unbalanced syllables -> strange rhythm; mixed styles blend poorly; "AI-flavored" lyric red flags. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official: fix the seed when testing parameters because "tuning factors and random factors sometimes have comparable influence"; consistency: lm_temperature ~0.7-0.85; diversity: 0.9-1.1 and batch > 1. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md); [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- Official LM defaults: lm_temperature 0.85, lm_cfg_scale 2.0, lm_top_k 0, lm_top_p 0.9, lm_negative_prompt "NO USER INPUT". DiT: Turbo 8 steps, guidance auto-corrected to 1.0, shift 3.0 for turbo; best quality = base model 64+ steps, guidance 7-9, shift 3.0. — [Tutorial](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md); [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- ComfyUI node defaults match: cfg_scale 2.0, temperature 0.85, top_p 0.9, top_k 0, min_p 0; ComfyUI template: KSampler 8 steps, cfg 1, euler, simple; ModelSamplingAuraFlow shift 3; seed fixed. — [docs.comfy.org node](https://docs.comfy.org/built-in-nodes/TextEncodeAceStepAudio1.5); [ComfyUI template](https://github.com/Comfy-Org/workflow_templates/blob/main/templates/audio_ace_step_1_5_checkpoint.json)
- Community (Graydient, XL only): about 1 excellent result per 2-3 generations; CFG 3.5-4.5 for XL base. — [Graydient deck](https://docs.google.com/presentation/d/1PjlqimpO2XUxUwTj8BbDNZV4y4hIRCow/htmlpresent)
- Community (HN): iterate by changing tags first, then one lyric section at a time. — [Hacker News](https://news.ycombinator.com/item?id=46948483)

### Inferences
- Always set `language` = "en" explicitly (ComfyUI has no auto-detect path; "unknown" exists but gives the encoder no language hint).
- Write repeated choruses out in full each time; use `[Final Chorus]` / `[Outro Chorus]` for the last one (attested tags).
- For drafting batches, keep temperature 0.85 and vary seed; for "lock-in" re-rolls of a chosen arrangement, lower temperature to ~0.7 per the official consistency tip.
- Expect to generate several seeds per song; adherence to style and lyrics is officially weaker than Suno-v5.
- Regional dialect spellings (e.g., "'til", "'round", dropped g's) appear in official country lyrics (example_31: "'round", "'til") and are fine; heavy phonetic respellings are untested.

### Gaps
- No source quantifies how `language` affects English pronunciation, or tests dialect/phonetic spelling for Southern accents.
- No official guidance on the ComfyUI LM `cfg_scale` range for quality beyond the 2.0 default.
- Reddit threads on ACE-Step 1.5 prompting were not surfaced by search; community evidence here comes from GitHub discussions, HN, and vendor blogs.
