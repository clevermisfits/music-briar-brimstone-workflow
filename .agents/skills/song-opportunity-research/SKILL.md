---
name: song-opportunity-research
description: Weekly vidIQ research run that finds trending, low-competition song ideas for Briar & Brimstone (Dark Country, Southern Gothic, Appalachian Outlaw) from YouTube long-form, Shorts, TikTok and Reels outliers, listener comments and keyword gaps, then scores them and writes song briefs with ready-to-run New-SongDraft.ps1 commands. Use when the user asks for new song ideas, what is trending in the genre, song opportunities, or to run the weekly song research.
---

# Weekly Song Opportunity Research Run (Briar & Brimstone)

Find song concepts for Briar & Brimstone that small channels are already proving on YouTube and short-form, that listeners are asking for in comments, and that have searchable, low-competition keywords. Turn the best into briefs this repo's pipeline can draft straight away.

All research goes through the vidIQ MCP tools (server `vidiq`, tools `vidiq_*`; read each tool's schema before calling via `call_mcp_tool` if lazy-loaded). They spend the user's vidIQ credits, so the credit rules here are hard limits.

## Weekly inputs

Fill these from the user's message. Anything not given takes the default; state the final inputs in one short block before the pre-flight check. Ask only if the budget is missing and the user did not say "default". Call `vidiq_balance` (free) before asking. Work out the per-run allowance (total credits ÷ weekly runs left before `renewableResetsAt`, counting this one), then recommend the largest mode that fits inside it and show that sum in the question. For example, 80 credits two weeks before reset allows about 40 per run, so recommend Lean: Standard would leave nothing for next week.

| Input | Default |
|---|---|
| **Run Date** | today (YYYY-MM-DD) |
| **Genre / Mood Seeds** (2–3 max) | `Dark Country` (the constant core seed), `Southern Gothic`, `Appalachian Outlaw` |
| **Lyrical / Narrative Angles to Test** (optional) | `murder ballad`, `outlaw anthem`, `revival / hellfire gospel` |
| **Max Channel Size** | under 100,000 subscribers; prioritize under 25,000 |
| **Time Window** | last 30 days (`publishedWithin: thisMonth`); widen to `threeMonths` only if fewer than 5 usable outliers appear, or from the start for the rotated seed if the previous report says the 30-day window was `MIX`-dominated |
| **Credit Budget Cap** | `Lean` 35, `Standard` 75 (default), `Sprint` 110 (see "Budget modes") |
| **Skip List** | everything in `Research/skip_list.md`, plus anything the user pastes |

### Rotate one seed per week

Keep **Dark Country** constant every week so its momentum can be compared run to run. Swap the other seed slot (or the angle) for an experimental modifier each week: a narrative angle, a listening context, or a sub-genre blend from the vocabulary below. Before choosing, read the newest reports in `Research/` and pick a modifier that was not used in the last 3 runs, so credits are not spent rediscovering the same videos. Start with the newest report's "Next run suggestions" section. Near-miss concepts (55–64) that lacked comment evidence are good candidates for the rotated slot, because one comment pull on their outliers can lift them. Say which seed is constant and which rotated.

### Genre search vocabulary

Use these as `keyword` / `titleQuery` / `query` values. Pick the phrase per seed that best fits this week's angle; do not spend a call per phrase.

What worked in past runs:
- **Outlier searches:** phrases ending in `song` or `ballad` (e.g. `southern gothic murder ballad song`) return single songs. Phrases ending in `music` (e.g. `dark country music`) return almost nothing but hour-long mixes.
- **Shorts searches:** use one seed's phrase. Never join several seeds into one query: `dark country southern gothic murder ballad song` returned horror-story shorts, memes and a kids' song.
- **`keyword_research`:** use the broad 2–3 word primary phrases (`southern gothic music` returned 40 related rows). Long, specific phrases (`appalachian folk horror song`) come back with under 750 searches and only a few related rows.

| Seed | Primary phrases | Long-tail and adjacent phrases |
|---|---|---|
| Dark Country | `dark country music`, `dark country song` | `dark americana`, `western gothic`, `outlaw country dark`, `dark western song`, `revenge country song` |
| Southern Gothic | `southern gothic music`, `southern gothic song` | `americana noir`, `swamp gothic`, `gothic americana`, `dark folk southern`, `haunted bayou song` |
| Appalachian Outlaw | `appalachian folk dark`, `appalachian murder ballad` | `murder ballad`, `dark bluegrass`, `old time music dark`, `moonshine song`, `holler ghost song`, `coal miner song` |

Narrative angles that fit the project's presets: murder ballad, traditional / public-domain revival, revival or hellfire gospel, outlaw anthem, revenge song, deal with the devil / crossroads, prison or chain-gang song, ghost or haunting story, moonshine and hollers, coal country, dark lullaby, river baptism.

## Execution rules and credit guardrails

1. **Pre-flight check (0 credits).** Call `vidiq_balance` first and report the remaining credits and the reset date. Then list every call you plan to make, with its credit cost, using the plan for the chosen budget below. If the plan exceeds the cap, or would leave too little for the rest of the month's weekly runs (remaining credits ÷ weeks until reset), trim calls before proceeding. Keep a running tally as you go and never exceed the cap; a widened time window replaces a later call, it does not add one. Credits come from one monthly pool, so one unconstrained run can burn a month's research.
2. **Allowed tools (5 credits each):** `vidiq_outliers`, `vidiq_trending_videos`, `vidiq_instagram_tiktok_outlier_search`, `vidiq_tiktok_trending_sound_search`, `vidiq_video_comments`, `vidiq_comment_insights` (async: poll `vidiq_job_poll`, which is free, until complete), `vidiq_keyword_research`, `vidiq_channel_stats`, `vidiq_video_stats`, and `vidiq_video_transcript` only if a hook cannot be read from the title and comments. Check each tool's description for its stated cost before calling; if any shows more than 5 credits, do not call it.
3. **One exception, Sprint only:** a single `vidiq_watch_shortform_content` call (10 credits, async via `vidiq_job_poll`) on the strongest Short, TikTok or Reel from Phase 1, to break down its hook scene by scene. Never in Lean or Standard, never more than one.
4. **Banned for this run:** `vidiq_video_watch` (long-form watch, 25 credits), every generator (`vidiq_generate_*` including music, `vidiq_image_generate`, `vidiq_voiceover_generate`, `vidiq_motion_graphics`, `vidiq_edit_media`), thumbnail and clip tools, and script tools. Never publish, upload, reply, or change anything on any account.
5. **Signal isolation (anti-fluke filtering).**
   - Exclude major labels, VEVO, auto-generated `- Topic` channels, and channels over the Max Channel Size, unless you are only comparing a keyword. `- Topic` channels often show huge breakout scores on tiny subscriber counts (36x on 16 subscribers): list them under "Excluded" in the report rather than leaving them out silently.
   - Exclude uploads of established artists' songs (official, lyric videos, re-uploads, covers of famous songs), e.g. Johnny Cash, Tyler Childers, Colter Wall, Sturgill Simpson, Zach Bryan, Chris Stapleton, Hank Williams III, 16 Horsepower, The Devil Makes Three. They prove the genre, not an opening.
   - Tag long playlists and "1 hour dark country mix" uploads as `MIX`, along with any upload over about 10 minutes (the outliers tool returns each video's duration). A story-song music video up to about 10 minutes still counts as a single. Note `MIX` themes, but never count them as single-song outliers. In this niche the 30-day long-form feed is mostly `AI` mixes, so expect to tag most of it.
   - Tag channels that look AI-generated as `AI` (YouTube's AI label is rarely populated, so judge from the channel). Keep them: they are Briar & Brimstone's most direct competitors. Report them separately in the evidence.
   - Treat a single outlier on one channel as a possible fluke: a concept needs at least two independent channels (or one channel plus clear comment demand) before it can reach the rubric's High band for outlier proof.
6. **No hallucinated metrics.** Every number in a score cites a figure a vidIQ tool returned: views, subscribers, breakout score, views per hour, search volume, competition, overall score, or a verbatim comment. If a metric is missing, write `N/A` and score that criterion conservatively.
7. **Copyright.** Never transcribe or reproduce lyrics from outlier tracks or transcripts. Describe a hook in your own words ("a call-and-response 'who's gonna dig the grave' chorus" is fine; quoting the lyric is not). Briefs must be original premises, not rewrites of a specific song. Verbatim listener comments are evidence: quote them short (under about 25 words each).
8. **Privacy.** In any `userGoal` field write a generic goal such as "find song ideas for a small dark country music channel". Never include names, emails or this conversation.

### Budget modes

| Mode | Budget | Calls | Best for |
|---|---|---|---|
| **Lean Weekly Pulse** | 35 credits | 7 standard calls: 2 outlier, 2 comment, 3 keyword | Free plan (four weekly runs fit in its monthly pool) |
| **Standard Weekly Deep Dive** (default) | 75 credits | 15 standard calls: 4 outlier, 5 comment, 6 keyword | Pro / Boost plans |
| **Cross-Platform Sprint** | 110 credits | 20 standard calls + 1 short-form analysis (10 credits) | Testing a new sub-genre lane or a TikTok/Shorts hook |

Standard calls cost 5 credits; `vidiq_balance` and `vidiq_job_poll` are free. The exact call split:

| Phase | Lean (35) | Standard (75) | Sprint (110) |
|---|---|---|---|
| 1. YouTube long-form outliers | 1 (core seed) | 2 (core seed; rotated seed) | 3 (one per seed) |
| 1. YouTube Shorts outliers | 1 (rotated seed, one phrase) | 1 (rotated seed, one phrase) | 2 (core seed; rotated seed) |
| 1. TikTok / Reels outliers | — | 1 (core seed) | 1 (core seed) |
| 1. Trending velocity check | — | — | 1 (`vidiq_trending_videos`, core seed, `recentVph`) |
| 1. Short-form hook breakdown (10 cr) | — | — | 1 (`vidiq_watch_shortform_content` on the top short-form outlier) |
| 2. Comments on shortlisted tracks | 2 | 4 | 5 |
| 2. Niche-wide comment demand | — | 1 (`comment_insights` discover) | 1 (`comment_insights` discover) |
| 3. Keyword research | 3 | 6 | 7 |
| **Total** | **7 calls, 35 credits** | **15 calls, 75 credits** | **21 calls (20 + 1), 110 credits** |

Cap the item count in each phase as written: no extra comment pages, no extra keyword calls "to be thorough". If a phase finishes under its allowance, carry the unused credits forward as savings, not into another phase, unless the user says otherwise.

## Phase 1: Outlier indie track discovery

- `vidiq_outliers` with `keyword` from the vocabulary table, `contentType` `long` or `short`, `publishedWithin: thisMonth`, `maxSubscribers: 100000`, `language: en`, `limit: 20`. Add `minEngagementRate: 0.02` if results fill with re-upload or content-farm channels.
- Standard and Sprint: one `vidiq_instagram_tiktok_outlier_search` on the core seed, `embeddingType: concept`, with `audienceQuery` like `Culture/Region: US South and Appalachia, Americana fans; Global: true; Demographics: adults 18-45 into dark country, southern gothic, folk horror and westerns;`. This catches short-form audio themes before they saturate YouTube.
- Sprint: one `vidiq_trending_videos` with `titleQuery` set to the core seed, `videoFormat: long`, `sortBy: recentVph`, `subscriberCountMax: 100000`. After shortlisting, one `vidiq_watch_shortform_content` on the strongest short-form outlier's full URL, to describe how its hook opens and loops (summarize it; do not transcribe lyrics).
- Drop anything on the Skip List and anything excluded by signal isolation.
- If fewer than 5 usable outliers remain (`MIX`, `- Topic` and excluded uploads do not count), re-run the weakest seed with `publishedWithin: threeMonths`, taking that call from Phase 3's allowance. Use a phrase ending in `song` or `ballad` for the re-run, and add `minEngagementRate: 0.02`.
- Shortlist the top **3 to 5 outlier tracks**: views far above the channel's subscribers or its typical upload (use the breakout score the tool returns). For each record: Title, Channel, Subscribers, Views, Breakout score, Upload age, Format (Long-form / Short / TikTok / Reel), Tags (`AI`, `MIX` if any), and the apparent musical and lyrical hook in your own words.

## Phase 2: Comment mining for listener demand

- `vidiq_video_comments` on the top 2, 4 or 5 shortlisted tracks (Lean, Standard, Sprint), `order: relevance`, `maxResult: 50`. One page per track; never page further.
- Choose by views, not by breakout score. Small videos have few comments: `maxResult: 50` returned 4 threads on a 6.2K-view song and 15 on an 11.7K-view one. Prefer shortlisted songs with 10K+ views. If none reach 10K, one comment slot may go to the highest-view `MIX` on a shortlisted theme, because mix comments tend to name listening contexts. Its comments count as comment evidence only, never as outlier proof.
- Record comments that push back on AI vocals (e.g. "get real humans, not AI") as a **risk** in the brief that relies on that track. Briar & Brimstone uses an ACE-Step vocal, so the brief should say to keep the AI-vocal disclosure plain.
- Standard and Sprint: `vidiq_comment_insights` `mode: discover`, `niche: "dark country and southern gothic music"`.
- Extract and cluster:
  1. **Explicit requests:** a theme, a sequel, a slower or acoustic version, a female or duet version, an instrumental, a crossover (e.g. "please make one about the flood").
  2. **Listening contexts:** where and why people play it. In this genre look out for video games (e.g. Red Dead Redemption, Hunt: Showdown), TV and film (e.g. Yellowstone, True Detective, Justified), tabletop campaigns, night drives, writing or reading horror, Halloween, working outdoors. Record only contexts the comments actually name.
  3. **Unmet emotional hooks:** the lyric moments, characters, voices or story beats commenters praise most, and what they say is missing.
- Ignore generic praise ("fire", "great song", emoji). Quote 2–3 verbatim comments per cluster as evidence, each with its source track.

## Phase 3: Low-competition keyword and gap validation

- Form the strongest **3 to 6** candidate concepts from Phases 1–2: genre + narrative angle + listening context, or a request listeners made.
- `vidiq_keyword_research` `mode: research`, `limit: 40`, on a broad 2–3 word phrase for each concept. It also returns related keywords, so one call can inform several concepts; the related rows are where usable long-tails come from. Long, specific phrases come back with under 750 searches and few related rows. Use `mode: matching_terms` when a concept needs long-tail variants that keep every seed word.
- The tool returns `volume` (a 0–100 score, not a search count), `competition`, `overall`, `estimatedMonthlySearch` and `searchDemandGrowthPct`. A null growth value means demand moved less than ±30%, not that data is missing. In the matrix, write Search Vol / Comp as `volume / competition (overall)`, with growth when the tool reports it.
- Prioritize **competition under 50** with an **overall score of 60+**, or a rising long-tail modifier with clear search intent. Use the field names the tool returns; if it gives no overall score, mark it `N/A`.
- Flag high-volume but saturated concepts (competition 70+) unless paired with a specific lower-competition angle (e.g. `murder ballad` saturated, `appalachian murder ballad female vocal` open).

## Phase 4: Score, rank and write song briefs

Read [rubric.md](rubric.md) (in this skill's folder) and score every candidate concept (minimum 5) against its bands: outlier & small-channel proof (25), search opportunity & competition (25), comment demand & requests (20), short-form hook & crossover (15), catalog fit & series potential (15). For catalog fit, "fits the lane" means a preset and persona in `Styles/genre_presets.json` can make it with no new tooling (ACE-Step vocals, acoustic instruments, 3/4 or 6/8 where the genre wants it). Show each criterion's points and the band, not only the total; do not inflate scores to fill the brief slots.

Verdicts (from the rubric): `GREENLIGHT` 80–100 (full track plus a Shorts teaser), `TEST SHORT` 65–79 (a 30–45 second demo tested on Shorts first), `SKIP` under 65 (goes to the Skip List).

### Required output format

1. **Credit usage summary:** each call made (tool, main parameters, credits), total spent, balance remaining (from a closing `vidiq_balance`).
2. **Ranked opportunity matrix** (Markdown table): Rank, Song Concept, Target Keyword, Search Vol / Comp, Outlier Ratio Evidence, Total Score (/100), Verdict.
3. **Top 3 actionable song briefs** (only concepts scoring 65+, i.e. `GREENLIGHT` or `TEST SHORT`; say so if fewer qualify). For a `TEST SHORT` brief, make the draft command a demo: add `-Duration 45 -Variations 2` and lyrics for only the hook section.
   - **Working title:** YouTube-search friendly with a clickable hook.
   - **Core musical direction:** sub-genre blend, tempo and energy, vocal style, matched to a preset and persona.
   - **Lyrical / narrative premise:** an original story grounded in the comment themes.
   - **Primary & secondary keywords:** verbatim from vidIQ.
   - **30-second Shorts hook idea:** the chorus or lyric moment to test first, described (lyrics are written later, originally).
   - **Draft command:** a ready-to-run line for this repo, e.g.
     `pwsh -File Scripts/New-SongDraft.ps1 -Title '<title>' -Preset <preset> -Persona <persona> [-Bpm <n>] [-Key '<key>'] [-TimeSignature <sig>] -Style '<song-specific touches>' -LyricsPath <slug>.txt`
     using only preset and persona names that exist in `Styles/genre_presets.json` (read it first).
   - **Traditional source** (only if the concept revives a traditional song): name it and say whether its public-domain status still needs checking. Never assert public-domain status without a source; the song is released with `-LyricsSource Traditional`.
   - **Evidence log:** outlier titles and links, and the verbatim listener comments behind the brief.
4. **Skip List additions:** `SKIP` concepts with their scores (mark the ones to re-test once they have comment evidence), keywords under 750 searches or with falling demand, queries that returned noise, and the **video IDs** already evaluated. Skip-list whole channels only when they are out of lane (e.g. biker rock, gym anthems). In-lane competitor channels stay searchable, so their next breakout still counts.
5. **Next run suggestions:** which seed or angle to rotate in next week (with a reason from this run's evidence), and any query changes that would cut noise. The next run reads this section first.

## Save the run

- Write the full report to `Research/<Run Date>-song-opportunities.md`.
- Append this run's Skip List additions to `Research/skip_list.md` under a `## <Run Date>` heading. Do not remove earlier entries.
- Do not create lyric files or run `New-SongDraft.ps1` unless the user asks. Offer to write original lyrics for a greenlit brief into `Lyrics/<slug>.txt` (no comments inside the file; add its provenance row to `Lyrics/README.md`).
- Leave committing to the user.

## Keeping the loop sharp

- **Every run:** check that the closing `vidiq_balance` dropped by exactly the credits you tallied. In the first run (2026-12-01), seven 5-credit calls took the balance from 80 to 45, as planned. If the drop is larger, a step fanned out into extra calls. Tell the user to check app.vidiq.com → Account Settings → MCP → Recent Activity, and cap that phase's item count lower in this file.
- **Calibration:** when the user reports a released song's 28-day click-through rate and average percentage viewed, add a row to `Research/calibration.md` (song, release date, run report it came from, rubric score per criterion, CTR, average % viewed). Once it has 5 or more rows, check the calibration rule in [rubric.md](rubric.md) at the start of each run and propose any weight change to the user.
