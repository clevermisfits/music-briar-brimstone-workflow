# Lyrics

ACE-Step reads each `.txt` file as-is, section tags included, so the files hold only the lyric (no comments or credits). Provenance and suggested settings are kept here instead.

| File | Source | Suggested draft |
|---|---|---|
| `smoke_test.txt` | Original, written for this project | `-Preset appalachian-outlaw -Duration 30 -Variations 1` |
| `where_the_briar_grows.txt` | Original, written for this project | `-Preset southern-gothic` (try `-Persona duet`; `-Preset brimstone-gospel` for a revival take) |
| `pretty_polly_traditional.txt` | Traditional Appalachian murder ballad (Roud 15), public domain; this text follows the common Appalachian set of verses | `-Preset murder-ballad` (3/4) |

When registering a traditional song, list the composition as **Traditional** (public domain) and credit only your arrangement; see `Docs/DISTRIBUTION_RUNBOOK.md`.

Long lyrics in a short `-Duration` get rushed or dropped. Run `Scripts/Test-VocalLyrics.ps1` on the stems to check every line was sung.
