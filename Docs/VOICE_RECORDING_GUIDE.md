# Voice recording guide for RVC training

What to record so Applio can learn your voice well enough to replace the lead vocal in Graph B. The model learns the **timbre of whatever you give it**, across the **pitches, vowels and loudness levels you give it**. It cannot invent a range or a style it never heard, so the goal is variety, recorded cleanly.

The material below runs about **14–16 minutes raw**, which leaves **10+ minutes** after mistakes and silences are cut. Every lyric and sentence here is original and free to use.

## 1. Setup (same for every take)

| Thing | Do this | Why |
|---|---|---|
| Room | The quietest, most "dead" room you have (soft furnishings, closet of clothes, duvet behind you). No fans, fridge or traffic. | RVC learns room sound and noise as if they were your voice. |
| Mic | One mic, the same for every session. Pop filter. About 15–20 cm (a hand's width plus a bit) from your mouth, slightly off-axis. Keep that distance. | Changing distance changes tone; the model averages it into mush. |
| Format | Mono WAV, 44.1 or 48 kHz, 24-bit. | Lossless. `Prep-VocalDataset.ps1` converts to 40 kHz 16-bit mono later. |
| Level | Loudest notes peak around −6 dBFS, normal singing around −18 to −12. **Never clip.** | Clipped takes are useless; the prep script warns about them. |
| Processing | **Completely dry.** No reverb, delay, EQ, compression, noise reduction, pitch correction or doubling, in the interface or the DAW. | The model must hear your raw voice. Effects get baked in. |
| Monitoring | Closed-back headphones, low volume. Any guide track or click only in the headphones. | Any backing music in the recording ends up in the model. |
| Recording app | MorningDAW works: a new project, one audio track, record each take, then export each take as its own WAV. | |

Record **short takes** (30 seconds to 2 minutes each). Cut out coughs, talking, false starts, laughter and long pauses inside a take before you export. The prep script only trims silence at the **start and end** of each file.

Save every take as a WAV in one folder, for example `workspace\RawVocals\Takes\`, with names like `03_song2_neon_bloom_take1.wav`.

> **Briar & Brimstone status.** This project starts on ACE-Step's own vocals (no RVC swap). This guide is for later, when you train your own voice for the project. Once it is deployed with `Deploy-VoiceModel.ps1`, set `DefaultVoiceModel` in `studio.config.local.json` and every export uses it.
>
> **For this genre, add to the material below:** extra takes in your **lowest chest register** (the dark-country and outlaw presets sit low), some **gritty but unstrained** lines (rasp from tone, not from shouting), a few lines in a **plain Appalachian / Southern delivery** if that is how you will sing these songs, and a slow **3/4 ballad** take with long held notes. Duets need care: the vocal stem holds both singers, and RVC would turn **both** into your voice. For `duet` persona songs, keep the ACE-Step vocal (`-SkipRvc`) or re-draft the song with a solo persona before converting.

## 2. How to voice it

- **Sing like you will sing in your songs.** Same accent, same tone, same attitude. If you mostly sing soft pop, most of your material should be soft pop.
- **Cover your whole comfortable range,** from your lowest solid note to your highest *comfortable* note (chest, mixed and head voice or falsetto). Do not strain or shout: strained notes teach the model a strained sound.
- **Use three loudness levels** across the takes: **soft** (intimate, close to a whisper but still sung), **medium** (normal), **strong** (full voice, not screaming). The section headings below say which to use.
- **Clear consonants, natural breaths.** Don't hide breaths, but don't exaggerate them either.
- **No harmonies, no impressions.** Only your own lead voice. Don't imitate another singer.
- **Melodies:** sing the songs below to any melody you like. Making up your own is fine, or sing them over your own ACE-Step drafts in your headphones (bleed-free). Do not use famous songs' melodies; you will be singing these a lot.
- **Spread it over sessions** if you can (two or three days). Warm up first, drink water, stop when your voice gets tired. A tired voice in the dataset gives a tired model.

## 3. What to record

| # | Section | Loudness | Target time |
|---|---|---|---|
| A | Sustained vowels | soft → strong | 1:30 |
| B | Slides and scales | medium | 1:30 |
| C | Spoken sentences | medium, natural | 2:00 |
| D | Song 1 *Paper Lanterns* (ballad) | soft | 2:00 |
| E | Song 2 *Neon Bloom* (upbeat pop) | medium | 2:00 |
| F | Song 3 *Iron and Rain* (rock) | strong | 2:00 |
| G | Song 4 *Slow Honey* (R&B / soul) | soft–medium, some falsetto | 2:00 |
| H | Song 5 *Back Roads* (folk / storytelling) | medium | 2:00 |
| | **Total** | | **about 15:00** |
| — | Holdout *Morning Glass* (not for training) | medium | 0:30 |

If you have time for more, record second takes of songs D–H in a different key (higher or lower). Range variety helps more than extra minutes of the same thing.

### A. Sustained vowels (about 1:30)

On a comfortable middle note, hold each vowel for 4–5 seconds, first soft, then medium, then strong. Then repeat the set a few notes higher and a few notes lower.

> **ah** (as in *father*) · **eh** (*bed*) · **ee** (*see*) · **oh** (*go*) · **oo** (*moon*) · **ay** (*day*) · **eye** (*my*) · **ow** (*now*)

### B. Slides and scales (about 1:30)

1. **Sirens:** on "oo", then on "ah", slide smoothly from your lowest comfortable note to your highest and back, five times each.
2. **Five-note scales:** sing "do-re-mi-fa-sol-fa-mi-re-do" on **"la"**, starting low and moving up a step each time until you reach the top of your comfortable range. Then repeat on **"no"**.
3. **Octave jumps:** "ah" on a low note, jump up an octave, hold, come back. Five times at different starting notes.

### C. Spoken sentences (about 2:00)

Read these in your natural speaking voice at a relaxed pace, one breath per line. They cover the sounds of English, so the model learns your consonants.

1. The quick grey fox jumped over the sleeping village dog.
2. She sells sea glass by the shore every Thursday morning.
3. A thick fog rolled through the valley before the bells rang.
4. Please bring the blue jacket, the brown boots and a warm hat.
5. Jazz music drifted from the window above the busy square.
6. My sister measured the treasure with a ruler and a rope.
7. Whose voice was that, whispering through the hallway at night?
8. Eight yellow ships sailed quietly toward the northern harbor.
9. The judge enjoyed a cheese sandwich and a cup of tea.
10. Thunder shook the old theater while the choir kept singing.
11. We waited by the gate until the wagon wheels stopped turning.
12. Vivid violet flowers grew wild along the river path.
13. Should the shy child show you the shiny shell she found?
14. Bright lights flickered over the frozen lake at midnight.
15. Zoe's puzzle had a dozen pieces missing from the corner.
16. Each choice you make changes the shape of tomorrow.
17. The usual pleasure of a long vacation is the leisure.
18. Kind words cost nothing, but they can carry a whole day.
19. Robert wrote ninety-nine letters and never sent a single one.
20. Hold the high note, breathe deep, and let the sound ring out.

### D. Song 1 — *Paper Lanterns* (ballad, soft, 2:00)

Slow tempo. Sing softly and close, with long held notes at the ends of lines.

> **Verse 1**
> We hung paper lanterns on the old garden wall
> Watched them sway like secrets that would never fall
> You said the light was borrowed from a summer far away
> I held it in my hands and tried to make it stay
>
> **Chorus**
> Glow, glow, little lantern, don't you fade
> Carry all the promises the two of us made
> When the wind comes calling and the night grows long
> Glow, glow, little lantern, be my song
>
> **Verse 2**
> Now the paper's yellow and the string is wearing thin
> Still I light them every June and let the evening in
> Every flame a memory, every shadow soft and slow
> Telling me that some things never really go
>
> **Chorus** (repeat)
>
> **Outro**
> Be my song… be my song… glow…

### E. Song 2 — *Neon Bloom* (upbeat pop, medium, 2:00)

Mid-to-fast tempo, bright and smiling, clear rhythmic consonants.

> **Verse 1**
> Streetlights flicker on, the city starts to hum
> Bass is in the pavement and it's calling everyone
> Got my best shoes on and a pocket full of plans
> Tonight I'm gonna dance like nobody understands
>
> **Pre-chorus**
> Oh-oh, feel it rising
> Oh-oh, colours colliding
>
> **Chorus**
> We're a neon bloom, light up the room
> Petals made of laser beams and silver perfume
> Turn the music loud, we're above the crowd
> Shining like a neon bloom, shining like a neon bloom
>
> **Verse 2**
> Taxi window down and the radio is gold
> Every song's a story that's been waiting to be told
> Spinning through the lights till the sky turns pink and blue
> Every little heartbeat keeps the rhythm coming through
>
> **Pre-chorus** and **Chorus** (repeat)

### F. Song 3 — *Iron and Rain* (rock, strong, 2:00)

Full voice with grit in the **tone**, not in the throat. Strong but never shouted. Hold the long notes.

> **Verse 1**
> Steel bridge humming underneath my feet
> Storm clouds marching down an empty street
> I've been running on a broken engine
> Never stopping, never asking why
>
> **Chorus**
> Bring the iron, bring the rain
> I will stand here just the same
> Let the thunder call my name
> I won't break, I won't break again
>
> **Verse 2**
> Every scar's a map of where I've been
> Every fall's a place to start again
> Turn the amplifier up to heaven
> Let the whole world hear the fire inside
>
> **Chorus** (repeat)
>
> **Bridge** (build from medium to strong)
> Higher, higher, through the wire
> Burning brighter, never tired
> Hold on, hold on, hold on…

### G. Song 4 — *Slow Honey* (R&B / soul, soft–medium, 2:00)

Relaxed and smooth. Add small runs (a few quick notes on one syllable) where it feels natural, and sing the lines marked *(falsetto)* in your light head voice.

> **Verse 1**
> Sunday morning, coffee on the stove
> Your hand in mine and nowhere else to go
> Curtains glowing amber, take it slow
> Let the whole world wait outside the door
>
> **Chorus**
> Slow honey, pour it on me sweet
> Every little moment, honey, take your time with me
> *(falsetto)* Ooh, slow honey
> *(falsetto)* Don't you hurry, baby, stay with me
>
> **Verse 2**
> Vinyl crackling, someone's mellow tune
> Shadows dancing round the living room
> I could live forever in this afternoon
> Just the two of us and nothing new
>
> **Chorus** (repeat)
>
> **Ad-libs** (free, a few seconds each)
> Mmm… yeah, yeah… oh, take your time… ooh-ooh…

### H. Song 5 — *Back Roads* (folk / storytelling, medium, 2:00)

Conversational, like telling a story to a friend. Lots of different words and vowels.

> **Verse 1**
> Grandpa had a pickup with a crack across the glass
> Drove me down to Miller's pond to watch the herons pass
> He'd hum an old harmonica tune he never learned to play
> And tell me every fence post had a story, if you stay
>
> **Chorus**
> Take me down the back roads where the gravel sings
> Past the rusty mailbox and the cottonwood swings
> I don't need a highway or a big city sign
> Just the back roads, and a little more time
>
> **Verse 2**
> Now I'm living out in places where the traffic never sleeps
> Got a hundred friends on paper and a few I'll always keep
> But sometimes when the sky turns peach and quiet settles in
> I can hear that old harmonica calling me again
>
> **Chorus** (repeat)

### Holdout — *Morning Glass* (medium, about 0:30; do NOT put it with the training takes)

Record this once, in your normal medium voice. It becomes `RawVocals\test_clip.wav`: Applio never trains on it, so it shows how each checkpoint copes with something new.

> Morning glass on the windowsill
> Catching light while the house is still
> I've got a song I haven't sung
> Waiting at the tip of my tongue
> Open up, let the daylight in
> Every day's a place to begin

## 4. After recording

1. Listen through every take once. Re-record anything with clipping, background noise, a cracked note you would never use, or reverb from the room.
2. Put all takes, including the holdout, in one folder, then run:

   ```powershell
   pwsh -File Scripts/Prep-VocalDataset.ps1 -SourceDir workspace\RawVocals\Takes -HoldoutClip <holdout file name>.wav
   ```

   It reports the clean total in minutes and warns about clipped or silent takes. Aim for **10 minutes or more** of clean training audio; 15–20 is better.
3. Train following [APPLIO_8GB_RUNBOOK.md](APPLIO_8GB_RUNBOOK.md).

## 5. Matching your drafts

RVC changes the **timbre**, not the melody. If the ACE-Step draft's singer is far higher or lower than your voice (for example a female lead and you sing an octave lower), convert with `Export-SongStems.ps1 -PitchShift -12` (or `+12`) so the converted vocal sits in a range your model actually learned. Putting your highest and lowest comfortable notes in the training set, as above, gives the most room.
