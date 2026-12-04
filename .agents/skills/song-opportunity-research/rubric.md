# Song Opportunity Scoring Rubric (100 points)

Score every candidate concept against these bands so scores stay consistent week to week. Pick the band the evidence supports, then a number inside it. Each score must cite observed **YouTube Music metrics** (play counts, artist subs/monthly audience, autocomplete, community playlist contexts, YTM comments), **X or Bluesky evidence** (likes, reposts, replies, views on X, dates, verbatim requests), or **vidIQ figures** (breakout score, search volume, competition, comments); a missing metric is `N/A` and lands in the Low band.

For criterion 1, a concept whose only evidence is `MIX` uploads, or one channel's uploads, stays in the Low band (8 at most), however high the breakout score or play count. Hour-long `AI` mixes can post 20x–46x without proving that a single song works. For criterion 3, comments that were not mined (and have no playlist listening context) count as `N/A`, which lands in the Low band. Say so in the score note, so a follow-up pull knows which track could lift the concept.

X and Bluesky posts (and any Reddit threads the user pastes in; Claude's tools cannot open Reddit) count toward criterion 3 (demand) and criterion 4 (timing), never criterion 1. In criterion 3, each distinct poster or replier counts as one distinct commenter, but a single post with its replies is one source: one viral request post reaches Mid at most until a second post or YouTube comments back it up. Likes, reposts and views are not commenters.

Weights can change after calibration (see "Calibration" below); the current weights are the ones in this table.

| Criterion | Weight | Low (weak signal) | Mid (viable signal) | High (strong signal) |
|---|---|---|---|---|
| **1. Outlier & small-channel proof** | **25** | **0–8:** views/plays mostly from large channels (over 100K subs or >100K monthly audience on YTM), or under 2x the channel's norm. | **9–17:** 1–2 small channels hitting 3x–5x views relative to subs (or strong single-song YTM plays on <100K subs), posted recently. | **18–25:** 2+ independent small channels (under 25K subs) hitting 5x–10x+ views/plays on single songs. |
| **2. Search opportunity & competition** | **25** | **0–8:** vidIQ competition over 65, near-zero search volume, or heavy established-artist & AI-cover saturation on YTM with no autocomplete signal. | **9–17:** vidIQ competition 45–65 with moderate volume, or (in a 0-credit YTM run) clear YTM autocomplete presence with moderate single-song competition (`vidIQ Vol/Comp: N/A`). | **18–25:** vidIQ competition under 45, overall score 60+, and 3+ clear long-tail modifiers (or in a 0-credit YTM run, direct YTM autocomplete entity/phrases with zero legacy-star dominance on the Songs tab). |
| **3. Comment demand & requests** | **20** | **0–6:** generic praise only, or comments disabled/unmined with no playlist context. | **7–13:** listeners describe a mood or listening context in comments, community playlist titles, or X and Bluesky posts (e.g. "night drive through the hollers", "RDR2 campfire", "haunted bayou") but make no direct requests. | **14–20:** 3+ distinct commenters (or clear cross-track request patterns) explicitly ask for a topic, a style twist, a sequel, or "more of this sound". |
| **4. Short-form hook & crossover** | **15** | **0–5:** slow-burn structure with no clear 15–30 second lyrical or musical hook. | **6–10:** a strong chorus or premise that translates cleanly to YouTube Shorts or mood playlists, or a confirmed in-lane show, game, or film release, or a `Research/seasonal_calendar.md` window, whose demand starts within 8 weeks and that the song can ride (and can still meet that window's release-by date). | **11–15:** an active breakout on Shorts, TikTok, Reels, or FB-to-YT discovery, or a lyric/concept built for looping clips. |
| **5. Catalog fit & series potential** | **15** | **0–5:** a novelty trend likely dead in two weeks, or outside the Briar & Brimstone lane (needs a sound or voice the presets cannot make). | **6–10:** fits a preset and persona in `Styles/genre_presets.json` as a standalone release. | **11–15:** fits naturally *and* supports a 3–5 song mini-series or playlist: a recurring place or characters (e.g. Bramble County), a murder-ballad or traditional-revival run, a revival-gospel cycle. |

## Decision thresholds

| Score | Verdict | What to do |
|---|---|---|
| **80–100** | `GREENLIGHT` | Produce the full track, with a matching Shorts teaser built around the core hook. |
| **65–79** | `TEST SHORT` | Produce a 30–45 second chorus or verse demo first (`New-SongDraft.ps1 -PlanOnly`, then `-AbcPath <score> -Variations 2` with `-MaxDuration` sized from the score) and test it on YouTube Shorts before committing full production time. |
| **Under 65** | `SKIP` | Add the keyword or theme to `Research/skip_list.md`; mark near-misses (55–64) for targeted Stage 2 vidIQ comment/keyword validation if desired. |

## Calibration

After **5 released songs** are logged in `Research/calibration.md` (each with its rubric score and its 28-day click-through rate and average percentage viewed), compare scores with results. If the best performers consistently score high on **Comment demand** while their **Search opportunity** is mid-tier, propose moving 5 points from criterion 2 to criterion 3. Music discovery on YouTube often rewards emotional resonance in browse feeds over pure search volume. Propose the change to the user; edit the weights in this file only after they agree, and note the date and reason under this heading.
