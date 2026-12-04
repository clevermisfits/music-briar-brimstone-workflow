# Research

Song-idea research for Briar & Brimstone, made by the `song-opportunity-research` skill (`.claude/skills/song-opportunity-research/SKILL.md`).

| File | Contents |
|---|---|
| `<YYYY-MM-DD>-song-opportunities.md` | One weekly run (YouTube Music direct plus an X/Bluesky social pulse by default, or `vidIQ` enrichment when requested): social pulse and upcoming calendar, ranked opportunity matrix, song briefs with `New-SongDraft.ps1` commands, evidence |
| `skip_list.md` | Themes, keywords and channels to leave out of future runs; each run appends to it |
| `seasonal_calendar.md` | Holiday and seasonal demand windows (Valentine's, Easter, patriotic days, Halloween, Christmas, and more) with start-drafting, submit-to-Symphonic, and release-by dates and genre angles; rolled forward each December |
| `title_backlog.md` | Evergreen Dark Country title ideas, grouped by theme with top picks and a status for titles in progress; check a title with the research skill before drafting it |
| `calibration.md` | Released songs' rubric scores next to their 28-day CTR and average % viewed, used to re-weight the rubric after 5 releases |

The scoring bands and verdict thresholds (80+ `GREENLIGHT`, 65–79 `TEST SHORT`, under 65 `SKIP`) are in `.claude/skills/song-opportunity-research/rubric.md`.

To run it, ask for "this week's song research" (or "find new song ideas"). By default, the skill runs a **0-credit YouTube Music direct pass** (`music.youtube.com` via browser), then a **0-credit social pulse** on X and Bluesky (in the built-in browser, signed in by you, read only: listener requests, genre talk, and upcoming shows, games, and films; Reddit is refused by all of Claude's tools), and outputs a **Targeted vidIQ Follow-Up Queue**. Only if you explicitly ask to use vidIQ (optionally with a budget: `Lean` 35, `Standard` 75, `Sprint` 110 credits) does it run vidIQ MCP enrichment, using the YouTube Music findings to focus credit spend. The reports hold public data only: YouTube/YouTube Music titles, channel names, view/play counts, and short comment quotes, plus X and Bluesky post quotes with dates, engagement and search URLs, and upcoming-release dates (no usernames or handles).
