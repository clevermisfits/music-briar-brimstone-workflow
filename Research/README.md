# Research

Song-idea research for Briar & Brimstone, made by the `song-opportunity-research` skill (`.claude/skills/song-opportunity-research/SKILL.md`).

| File | Contents |
|---|---|
| `<YYYY-MM-DD>-song-opportunities.md` | One weekly run: credit usage, ranked opportunity matrix, song briefs with `New-SongDraft.ps1` commands, evidence |
| `skip_list.md` | Themes, keywords and channels to leave out of future runs; each run appends to it |
| `calibration.md` | Released songs' rubric scores next to their 28-day CTR and average % viewed, used to re-weight the rubric after 5 releases |

The scoring bands and verdict thresholds (80+ `GREENLIGHT`, 65–79 `TEST SHORT`, under 65 `SKIP`) are in `.claude/skills/song-opportunity-research/rubric.md`.

To run it, ask Claude Code for "this week's song research" (or "find new song ideas"), optionally with a budget (`Lean` 35, `Standard` 75, `Sprint` 110 vidIQ credits), angles to test, or extra skip items. The vidIQ connector must be connected. The reports hold public YouTube data only (titles, channel names, view counts, short comment quotes).
