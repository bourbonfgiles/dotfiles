# StarCraft II

The Quickshell checkpoint panel (`quickshell/Checkpoints.qml`, `quickshell/Sc2.qml.tmpl`)
shows `checkpoints/<matchup>.txt` beside the game window while you play: `zvt.txt`, and
`zvr.txt` for a Random opponent. It reads the clock and races from SC2's own API
(localhost:6119) and re-reads the file at the start of each game.

```text
title: ZvP
phase 2:30 Early game | 3 bases | Scout their tech  # a phase and its overall goals
4:00 eco Drones: aim 42, pro 50                     # m:ss kind text
2:30 scout Ling at their natural: Stargate?         # kinds: eco, scout, read, tech
4:30 read No 3rd Nexus, lots of gates | all-in     # read: what you see | what to do
```

The panel shows the current phase's goals, what came due in the last 25 seconds, and the
next two checkpoints. "aim" worker counts are a realistic target, about 85% of "pro".

Worker targets came from well-rated Spawning Tool macro builds where a build states one
(verthimax's ZvT, ZvP and ZvZ standards, Harstem's phoenix PvT); the others are estimated
from those builds' supply. Pro timings for Hive (about 6:15-6:25), Vipers (7:30), Protoss's 4th Nexus (7:50), Templar
Archives (6:30-7:00) and Fleet Beacon (11:30) come from Spawning Tool pro builds; the rest is
general matchup guidance, written on 2026-12-08 for patch 5.0.17. Correct it as you learn.
