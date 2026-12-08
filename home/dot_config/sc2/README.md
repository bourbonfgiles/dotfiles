# StarCraft II

The Quickshell checkpoint panel (`quickshell/Checkpoints.qml`, `quickshell/Sc2.qml.tmpl`)
shows `checkpoints/<matchup>.txt` beside the game window while you play: `zvt.txt`, and
`zvr.txt` for a Random opponent. It reads the clock and races from SC2's own API
(localhost:6119) and re-reads the file at the start of each game.

```text
title: ZvP
path 3:40 roach Warren                              # the tech path cards: icon, label
phase 2:30 Early game                               # a phase heading
4:00 eco Drones 50                                  # m:ss kind text
2:30 scout Ling at natural: Stargate?               # kinds: eco, scout, read, tech (build)
4:30 read No 3rd Nexus | stop drones, 2 spines      # read: what you see | what to do
```

The right side is scouting, macro and your own build: reads say what to build or where
to go, never which units beat theirs. Unit answers are the `counter` and `army` lines,
shown left of the game. Fork lines (`- icon Caption | ? units | answer`) are no longer
drawn; only the Protoss files still have them.

The panel shows the build's tech path as icon cards (`quickshell/Sc2Icon.qml`, drawn for
this panel), then the whole game in phase sections, the current one lit. Keep each line a
glance: one short line, no explanations. Worker counts are pro targets.

Worker targets came from well-rated Spawning Tool macro builds where a build states one
(verthimax's ZvT, ZvP and ZvZ standards, Harstem's phoenix PvT); the others are estimated
from those builds' supply. Pro timings for Hive (about 6:15-6:25), Vipers (7:30), Protoss's 4th Nexus (7:50), Templar
Archives (6:30-7:00) and Fleet Beacon (11:30) come from Spawning Tool pro builds; the rest is
general matchup guidance, written on 2026-12-08 for patch 5.0.17. Correct it as you learn.

## Builds

The `tech` lines carry one sourced standard build per matchup, cut to its key steps: verthimax's
ZvP, ZvT and ZvZ standards, Harstem's phoenix PvT, MaxPax's oracle-blink PvZ and Kenosua's
3-gate PvP, all from Spawning Tool (patch 5.0.11, still valid on 5.0.17). The full orders are
in this branch's first commit.

## Replays

`replay.py` summarises a replay (both players' 30-second stats and build orders) for review:

```bash
python3 -m venv /tmp/sc2-venv && /tmp/sc2-venv/bin/pip install s2protocol
/tmp/sc2-venv/bin/python ~/.config/sc2/replay.py "<replay>.SC2Replay"
```

## Styles

`<matchup>.txt` is the macro plan; `<matchup>-roach.txt`, where there is one, the early-roach
plan. Pick with `sc2-style macro` or `sc2-style roach` between games: the panel reads it as
each game starts. Both are measured from pro replays (Spawning Tool, 12-worker patches), split
by whether the Roach Warren went down before 4:00.

## Now

`macro m:ss drones N queens N bases N` (pro medians due by then) and `look m:ss <icons>`
(buildings to scout for) fill the NOW card under the current phase: three big numbers and a
row of icons, readable in a glance.

## Report

When a game ends, the panel grades its replay (`report.py`, run from the venv that
`run_onchange_after_75-sc2` installs) against the same `macro` targets: drones, army supply,
queens and bases each minute 3:00 to 8:00 (green from 90 %, yellow from 75 %), supply blocked
and money banked. It names one focus for the next game: drones or army, whichever was furthest
behind. It shows right of the game (Sc2Report.qml) until the next game starts.
The focus is kept in `~/.local/state/sc2/focus` and shown in orange above the NOW card in
every game until a report replaces it.

In game, a sound plays as a row comes due: scouting (message-new-instant), reads
(dialog-warning) and army rows (bell), from the freedesktop sound theme through `pw-play`.

## Counters

`counter <their icons> | <your answers> | <don't build>` (single units, shown until mid
game) and `army <Name> | <their icons> | <your answers> | <don't build>` (compositions, from
mid game) draw an always-on chart in a sidebar left of the
game (Sc2Counters.qml): anti-cheese on top, armies below, both lit: their units in yellow, your answers in green, and the units
not to build crossed out in red.

## Patch facts the notes rely on (5.0.17)

From Blizzard's [5.0.17 patch notes](https://news.blizzard.com/en-us/article/24309308/starcraft-ii-5-0-17-patch-notes):
12 starting workers; Viper Abduct can no longer target Siege Tanks (bile them instead); one
bile breaks a Force Field; Psi Storm does 110 (a hydra has 90 HP); Colossus 10 (+5 vs Light);
Carapace upgrades cost 150/200/250; Hatcheries cost 275 and give 6 supply; larvae spawn every
10.7 s; Command Centers cost 400.

