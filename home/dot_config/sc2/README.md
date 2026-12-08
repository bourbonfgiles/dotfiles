# StarCraft II

The Quickshell checkpoint panel (`quickshell/Checkpoints.qml`, `quickshell/Sc2.qml.tmpl`)
shows `checkpoints/<matchup>.txt` beside the game window while you play: `zvt.txt`, and
`zvr.txt` for a Random opponent. It reads the clock and races from SC2's own API
(localhost:6119) and re-reads the file at the start of each game.

```text
title: ZvP
always: Spend it: bank under 400 minerals          # macro reminders, one lit at a time
4:00 eco About 50 drones                            # m:ss kind text
2:30 scout Ling to their natural: Stargate?         # kinds: eco, scout, read, tech
4:30 read 2 bases, no 3rd by 4:30 | roach-ravager   # read: what you see | what to do
```

Worker targets came from well-rated Spawning Tool macro builds where a build states one
(verthimax's ZvT, ZvP and ZvZ standards, Harstem's phoenix PvT); the others are estimated
from those builds' supply. The scouting, reads and tech lines are general matchup guidance,
written on 2026-12-08 for patch 5.0.17. Correct them as you learn.
