# Lyrics

ACE-Step reads each `.txt` file as-is, section tags included, so the files hold only the lyric (no comments or credits). Provenance and suggested settings are kept here instead.

| File | Source | Suggested draft |
|---|---|---|
| `smoke_test.txt` | Original, written for this project | `-Preset appalachian-outlaw -Duration 30 -Variations 1` |
| `where_the_briar_grows.txt` | Original, written for this project | `-Preset southern-gothic` (try `-Persona duet`; `-Preset brimstone-gospel` for a revival take) |
| `pretty_polly_traditional.txt` | Traditional Appalachian murder ballad (Roud 15), public domain; this text follows the common Appalachian set of verses | `-Preset murder-ballad` (3/4) |
| `only_god_judges_the_wicked.txt` | Original, written for this project | `-Preset brimstone-gospel -Persona duet -Bpm 94 -Key 'C minor' -TimeSignature 4/4` |
| `three_shots_on_marrow_ridge.txt` | Original, written for this project (45s Shorts demo) | `-Preset murder-ballad -Persona female-alto -Bpm 86 -Key 'D minor' -TimeSignature 3/4 -Duration 45 -Variations 2` |
| `wanted_mans_valentine.txt` | Original, written for this project (45s Shorts demo, Valentine's 2027) | `-Preset dark-country -Persona male-baritone -Bpm 72 -Key 'E minor' -TimeSignature 4/4 -Duration 45 -Variations 2` |

When registering a traditional song, list the composition as **Traditional** (public domain) and credit only your arrangement; see `Docs/DISTRIBUTION_RUNBOOK.md`.

Long lyrics in a short `-Duration` get rushed or dropped. Run `Scripts/Test-VocalLyrics.ps1` on the stems to check every line was sung.
