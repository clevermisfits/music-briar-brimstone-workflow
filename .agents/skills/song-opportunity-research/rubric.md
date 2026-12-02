# Song Opportunity Scoring Rubric (100 points)

Score every candidate concept against these bands so scores stay consistent week to week. Pick the band the evidence supports, then a number inside it. Each score must cite the vidIQ figures or verbatim comments behind it; a missing metric is `N/A` and lands in the Low band.

For criterion 1, a concept whose only evidence is `MIX` uploads, or one channel's uploads, stays in the Low band (8 at most), however high the breakout score. Hour-long `AI` mixes can post 20x–46x without proving that a single song works. For criterion 3, comments that were not mined count as `N/A`, which lands in the Low band. Say so in the score note, so the next run knows which pull could lift the concept.

Weights can change after calibration (see "Calibration" below); the current weights are the ones in this table.

| Criterion | Weight | Low (weak signal) | Mid (viable signal) | High (strong signal) |
|---|---|---|---|---|
| **1. Outlier & small-channel proof** | **25** | **0–8:** views mostly from large channels (over 100K subs), or under 2x the channel's norm. | **9–17:** 1–2 small channels hitting 3x–5x views relative to subs, posted in the last 90 days. | **18–25:** several small channels (under 25K subs) hitting 5x–10x+ views within the last 30 days. |
| **2. Search opportunity & competition** | **25** | **0–8:** competition over 65, or near-zero search volume with no matching long-tail terms. | **9–17:** competition 45–65 with moderate volume, or low competition on a very narrow long-tail query. | **18–25:** competition under 45, overall score 60+, and 3+ clear long-tail modifiers. |
| **3. Comment demand & requests** | **20** | **0–6:** generic praise only; no concrete requests or listening contexts. | **7–13:** listeners describe a mood or use (e.g. "night drive through the hollers", "Red Dead playlist") but make no direct requests. | **14–20:** 3+ distinct commenters explicitly ask for a topic, a style twist, a sequel, or "more songs like this". |
| **4. Short-form hook & crossover** | **15** | **0–5:** slow-burn structure with no clear 15–30 second lyrical or musical hook. | **6–10:** a strong chorus or premise that translates cleanly to YouTube Shorts. | **11–15:** an active breakout on Shorts, TikTok or Reels, or a lyric or concept built for looping clips. |
| **5. Catalog fit & series potential** | **15** | **0–5:** a novelty trend likely dead in two weeks, or outside the Briar & Brimstone lane (needs a sound or voice the presets cannot make). | **6–10:** fits a preset and persona in `Styles/genre_presets.json` as a standalone release. | **11–15:** fits naturally *and* supports a 3–5 song mini-series or playlist: a recurring place or characters (e.g. Bramble County), a murder-ballad or traditional-revival run, a revival-gospel cycle. |

## Decision thresholds

| Score | Verdict | What to do |
|---|---|---|
| **80–100** | `GREENLIGHT` | Produce the full track, with a matching Shorts teaser built around the core hook. |
| **65–79** | `TEST SHORT` | Produce a 30–45 second chorus or verse demo first (`New-SongDraft.ps1 -Duration 45 -Variations 2`) and test it on YouTube Shorts before committing full production time. |
| **Under 65** | `SKIP` | Add the keyword or theme to `Research/skip_list.md`; re-check only if a fresh breakout appears next quarter. |

## Calibration

After **5 released songs** are logged in `Research/calibration.md` (each with its rubric score and its 28-day click-through rate and average percentage viewed), compare scores with results. If the best performers consistently score high on **Comment demand** while their **Search opportunity** is mid-tier, propose moving 5 points from criterion 2 to criterion 3. Music discovery on YouTube often rewards emotional resonance in browse feeds over pure search volume. Propose the change to the user; edit the weights in this file only after they agree, and note the date and reason under this heading.
