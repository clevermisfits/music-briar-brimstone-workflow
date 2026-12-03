# Lyrics

ACE-Step reads each `.txt` file as-is, section tags included, so the files hold only the lyric (no comments or credits). Provenance and suggested settings are kept here instead.

| File | Source | Suggested draft |
|---|---|---|
| `smoke_test.txt` | Original, written for this project | `-Preset appalachian-outlaw -Duration 30 -Variations 1` |
| `where_the_briar_grows.txt` | Original, written for this project | `-Preset southern-gothic` (try `-Persona duet`; `-Preset brimstone-gospel` for a revival take) |
| `pretty_polly_traditional.txt` | Traditional Appalachian murder ballad (Roud 15), public domain; this text follows the common Appalachian set of verses | `-Preset murder-ballad` (3/4) |
| `only_god_judges_the_wicked.txt` | Original, written for this project | `-Preset brimstone-gospel -Persona duet -Bpm 94 -Key 'C minor' -TimeSignature 4/4` |
| `three_shots_on_marrow_ridge.txt` | Original, written for this project (45s Shorts demo) | `-Preset murder-ballad -Persona female-alto -Bpm 86 -Key 'D minor' -TimeSignature 3/4 -Duration 45 -Variations 2` |
| `every_saint_has_a_shovel.txt` | Original, written for this project | `-Preset outlaw-blues-rock -SyllablesPerSec 2.7 -Style 'The vocal is a laid-back blues delivery, behind the beat, with held notes and space between lines.'` (the chosen take used `-Seed 2870038153`) |
| `wanted_mans_valentine.txt` | Original, written for this project (45s Shorts demo, Valentine's 2027) | `-Preset dark-country -Persona male-baritone -Bpm 72 -Key 'E minor' -TimeSignature 4/4 -Duration 45 -Variations 2` |

When registering a traditional song, list the composition as **Traditional** (public domain) and credit only your arrangement; see `Docs/DISTRIBUTION_RUNBOOK.md`.

## Writing lyrics for ACE-Step

`New-SongDraft.ps1` checks each lyric against ACE-Step 1.5's official guidance and prints warnings (see `reports/ACE Step music quality practices.md`):

- **6-10 syllables per line**, with matching lines within a syllable or two of each other. Split long lines at their commas instead of rewording.
- **Section tags from the official examples:** `[Intro]`, `[Verse 1]`, `[Pre-Chorus]`, `[Chorus]`, `[Final Chorus]`, `[Bridge]`, `[Guitar Solo]`, `[Instrumental Break - Guitar Solo]`, `[Outro]`. A short ` - description` (1-4 words) helps; longer ones can get sung. Keep the description consistent with the caption.
- **Instrumental parts go in the song**, as a tag with no lines under it (e.g. `[Instrumental Break - Guitar Solo]`). A part generated separately will not share the song's chords.
- **End with an outro of 0-3 lines and an ending tag:** `[Final Chord]`, `[Final Guitar Strum]`, `[Song Ends Abruptly]`, `[Song Fades Out]` or `[Instrumental Fades Out]`.

ComfyUI makes ACE-Step fill the whole `-Duration`: too long gives a long instrumental vamp at the end, too short gets lines rushed or dropped. Leave `-Duration` off for full songs, and the script estimates it from the lyric's syllables and the preset's `syllables_per_sec`; `Set-SongEnd.ps1` then trims any leftover tail and prints the measured singing rate. Run `Scripts/Test-VocalLyrics.ps1` on the stems to check every line was sung.

The older lyric files predate these rules and still have long lines and no ending tag; reformat one before drafting it again.
