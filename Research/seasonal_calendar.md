# Seasonal Demand Calendar

When listeners go looking for holiday and seasonal songs, and the dates by which a Briar & Brimstone song must be underway to catch that demand. The `song-opportunity-research` skill reads this file at the start of every run.

## How the deadlines are worked out

- **Release by:** the date the song should be live everywhere, at or before demand starts climbing. Short holidays: 3 weeks before the day. Long seasons (Halloween, Christmas): 6–8 weeks before, because listeners start building playlists early.
- **Submit to Symphonic by:** release by minus 3 weeks, so Spotify for Artists editorial pitching unlocks (`Docs/DISTRIBUTION_RUNBOOK.md` asks for 2–3 weeks).
- **Start drafting by:** submit by minus 2 weeks, for drafting, picking a winner, stems, the MorningDAW mix, and `New-ReleasePackage.ps1`.
- The demand windows are planning estimates, not measured figures. When a run has evidence (YouTube Music autocomplete turning seasonal, vidIQ `searchDemandGrowthPct`, X or Bluesky posts asking for seasonal playlists), note it in that run's report and adjust this table if the timing is consistently off.

## 2027 deadlines

| Window | Holiday date | Demand window (est.) | Start drafting by | Submit to Symphonic by | Release by |
|---|---|---|---|---|---|
| Valentine's Day | Sun Feb 14 | late Jan – Feb 14 | **Dec 20, 2026** | Jan 3 | Jan 24 |
| Easter / revival | Sun Mar 28 | early Mar – Mar 28 | Jan 31 | Feb 14 | Mar 7 |
| Mother's Day | Sun May 9 | mid Apr – May 9 | Mar 14 | Mar 28 | Apr 18 |
| Memorial Day (patriotic) | Mon May 31 | mid May – May 31 | Apr 5 | Apr 19 | May 10 |
| Father's Day | Sun Jun 20 | late May – Jun 20 | Apr 25 | May 9 | May 30 |
| Independence Day (patriotic) | Sun Jul 4 | mid Jun – Jul 4 | May 9 | May 23 | Jun 13 |
| Labor Day | Mon Sep 6 | mid Aug – Sep 6 | Jul 12 | Jul 26 | Aug 16 |
| Halloween | Sun Oct 31 | mid Sep – Oct 31 | Aug 11 | Aug 25 | Sep 15 |
| Veterans Day (patriotic) | Thu Nov 11 | late Oct – Nov 11 | Sep 16 | Sep 30 | Oct 21 |
| Thanksgiving | Thu Nov 25 | early Nov – Nov 25 | Sep 30 | Oct 14 | Nov 4 |
| Christmas | Sat Dec 25 | Nov 1 – Dec 25 | Sep 27 | Oct 11 | Nov 1 |
| New Year's Eve | Fri Dec 31 | mid Dec – Jan 1 | Nov 5 | Nov 19 | Dec 10 |

**Shorts-only moments** (no distributor release; post a Shorts teaser of a catalog song on the day): Friday the 13th (Aug 13, 2027), the first frost or first snow, solstices.

**Clashes to plan around:** Veterans Day, Christmas, and Thanksgiving all start drafting between Sep 16 and Sep 30. One patriotic song released before Memorial Day can be re-promoted for July 4 and Veterans Day instead of writing three.

## Angles that fit the lane

Briefs stay original; traditional songs named here are candidates whose public-domain status must still be checked against a source before release (`-LyricsSource Traditional`).

| Window | Briar & Brimstone angles | Preset ideas | Traditional candidates to check |
|---|---|---|---|
| Valentine's Day | love that outlives the grave, a ghost lover keeping a promise, a jealous-heart murder ballad, an anti-Valentine for the jilted | `murder-ballad`, `southern-gothic`, `duet` persona | "Barbara Allen" (Child 84; ends with a rose and a briar on the graves) |
| Easter / revival | resurrection and river baptism, a tent-revival fire sermon, a sinner's last-chance plea | `brimstone-gospel` | "Down to the River to Pray" |
| Mother's Day | a mother's prayer for an outlaw son, a grave-tending song, inherited hymns | `dark-country`, `brimstone-gospel` | — |
| Patriotic (Memorial, July 4, Veterans) | a soldier's-eye ballad, the folded flag on the porch, a homecoming that never came, a veteran back in the holler | `dark-country`, `appalachian-outlaw` | "When Johnny Comes Marching Home" (1863) |
| Father's Day | a hard father's legacy, the son who became him, inheriting the still or the shotgun | `dark-country`, `appalachian-outlaw` | — |
| Labor Day | coal country, company towns, the mine that took them, picket-line grit | `appalachian-outlaw` | "Down in a Coal Mine" (1872) |
| Halloween | ghost ballads, the haunted holler, crossroads deals, witches and haints, revenants | `southern-gothic`, `murder-ballad` | "The Wife of Usher's Well" (Child 79) |
| Thanksgiving | homecoming to an empty table, gratitude after hard times, the prodigal's return | `dark-country` | — |
| Christmas | a dark carol, Christmas in the holler, a lonesome jailhouse Christmas, a Southern Gothic nativity | `brimstone-gospel`, `southern-gothic` | "The Cherry Tree Carol" (Child 54), "Coventry Carol", "Go Tell It on the Mountain" |
| New Year's Eve | last call, regrets toasted at midnight, a vow to leave the old life | `dark-country` | — |

**Patriotic songs:** keep them respectful and nonpartisan. Never imply the artist served, never name real fallen service members or real units, and keep the AI-generated vocal disclosure as for every release.

## Every year

- Re-promote last year's seasonal releases when their window opens (a fresh Shorts teaser and a playlist push) before deciding a new song is needed.
- Seasonal concepts scored `SKIP` are re-tested at next year's window, not dropped.
- In the first run of each December, roll this table forward a year: recompute the moving holidays (Easter; Mother's Day, the 2nd Sunday of May; Memorial Day, the last Monday of May; Father's Day, the 3rd Sunday of June; Labor Day, the 1st Monday of September; Thanksgiving, the 4th Thursday of November) and the three deadline columns.
