# StarCraft II

The Quickshell checkpoint panel (`quickshell/Checkpoints.qml`, `quickshell/Sc2.qml.tmpl`)
shows `checkpoints/<matchup>.txt` beside the game window while you play: `zvt.txt`, and
`zvr.txt` for a Random opponent. It reads the clock and races from SC2's own API
(localhost:6119) and re-reads the file at the start of each game.

Everything lives here, out of the way: the plans, `replay.py` and `report.py`, the panel's
QML (`quickshell/`, linked into the Quickshell config as `sc2/`), and in `research/` the
replay tools that measured the numbers (their data stays local, not in Git).

```text
title: ZvP
phase 2:30 Early game                  # a phase, named over DO NEXT
do 2:42 @32 hatch 3rd Hatch            # a step: ladder time, @supply for your own build, icon, label
do 4:00 scout Lings: 3rd               # no @: a time (scouts, army)
if 4:00 shrine Dark Shrine | Spores    # if you see: time it's likely, icon, what | do this
if 5:30+ hatch Minerals 500+ | Macro Hatch   # m:ss+: stays up to the end (the API can't see your bank)
```

The right side is all cards, read at a glance: DO NEXT (the next 4 steps in one row, so it never overloads;
done ones leave), SCOUT FOR (the `if` reads, from 45 s before they're likely to
2 minutes after; each says what to build or do, never which units: those are left) and NOW (the
targets), fixed at the bottom. Your own build is by supply, the usual build-order notation
(the opening's 14 gas trick, 15 overlord, 16 hatch, 18 gas, 17 pool); scouts and army are by time, as attacks are. The panel can't see your supply, so every card shows at its time and leaves 8 s after. Labels stay a word or two;
nothing is greyed out. Unit answers are the `counter` and `army` lines, shown left of the
game, never on the right.

Steps come from pro replays (12-worker patches): each building, gas, queen and upgrade at
its median start, the supply pros had then (to 2:00 their drones, which is their supply; after that
their drones plus the median non-worker supply, interpolated from each minute's stats), and
army counts at each minute. Upgrades start at their completion less research time. Macro hatches are hatches pros
built within 15 cells of another (expansions are 20+ away).

From 2:00, each card it can measure is at the later of the pros' and ladder players' median
start in that matchup (`research/tools/verify.py --fix`; Zerg: gas-trick games), then waits
for its requirements and keeps numbered cards in order (`research/tools/feasible.py`). Its
@supply is the median ladder supply at that time (`research/tools/supply.py`), one scale
so supply only rises. Overlords come from when Diamond players start each one
(`research/tools/overlords.py`). The opener before 2:00 is the pros' build. Unit stats and research times are
checked against BurnySc2's sc2-techtree data for 5.0.17 (extracted from the game; Liquipedia
refuses scripted fetches).

The targets (`macro` lines, also what the report card grades) are where you want to be, not
pros: the median Diamond 2 Zerg and Platinum 1 Protoss on ladder, from Spawning Tool's
Diamond- and Platinum-tagged 5.0.16-17 replays, by each player's MMR (EU season 69 bounds
from SC2 Pulse: Diamond 2 3573-3987, Platinum 1 3013-3160), at most 3 games a player.
Build steps keep the pros' order and supply, at ladder pace.

The Protoss files use the same `do` and `if` lines, keyed to supply the same way.

A random opponent reads "random" in the game's API all game, so the panel loads the `zvr`
or `pvr` plan. Once you see their race, press Super+Ctrl+Z, T or P (or run
`qs ipc call sc2 race zerg`) and the panel switches to that matchup's plan.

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
~/.local/share/sc2/venv/bin/python -I ~/.local/share/sc2/replay.py "<replay>.SC2Replay"
```

## Styles

`<matchup>.txt` is the macro plan; `<matchup>-roach.txt`, where there is one, the early-roach
plan. Pick with `~/.local/share/sc2/sc2-style macro` or `… roach` between games: the panel reads it as
each game starts. Both are measured from pro replays (Spawning Tool, 12-worker patches), split
by whether the Roach Warren went down before 4:00.

## Now

`macro m:ss drones N queens N bases N army N` (pro medians due by then) fill the NOW card
at the bottom: big numbers, readable in a glance.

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

