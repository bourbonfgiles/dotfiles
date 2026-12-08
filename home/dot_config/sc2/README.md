# StarCraft II

The Quickshell build panel (`quickshell/Builds.qml`, `quickshell/Sc2.qml.tmpl`) reads
these while you're in a game.

## Builds (`builds/`)

`zvt/` holds Zerg vs Terran builds, and so on. `zvx/` (and a `pvx/`, if you add one) is
shown in every matchup for that race. The panel opens the first file in name order and steps
through the rest with Alt+Z (Alt+Shift+Z back); the game clock carries on.

```text
name: Hatch first into safety roaches          # shown as the title
type: macro                                    # macro, timing or cheese
source: author · rating · https://...          # where it came from
workers: 66 by 5:00 — note                     # worker goals; the next one shows
0:45 16 Hatchery — natural                     # m:ss supply action — note
0:30 ? Overlord to their natural               # ? is a scouting reminder
if 3rd CC before 3:00: drone hard              # Adapt: shown under the steps
```

The steps and worker goals come verbatim from Spawning Tool. Scouting lines (`?`) and `if`
lines that a page didn't give are general guidance, added on 2026-12-08 for patch 5.0.17.
The panel also shows the supply the build has at this moment, to compare with yours.

## Asking (Alt+X)

Type what you scouted and press Enter; add ` / your plan` to have it judged. A card in
`cards/` that matches answers at once; otherwise Claude Code (`claude -p`, Sonnet) answers
in about 4 s.
If another of your builds fits better, the answer adds a Switch line.

The box also switches builds: `cheese`, `macro` or `timing` for the first of that kind,
`build blink` for the one whose name matches, `next` and `prev`, and `switch` alone to take
the last answer's suggestion. It's on by itself against the AI; Alt+Shift+X turns it on or off for other
games. Each game's questions and answers go to `~/.local/state/sc2/games/`, for the review
after the game.

## Cards (`cards/`)

One file per matchup (`zvt.txt`), cards separated by a blank line: a first line of
`match: words, that, find, it`, then the lines to show.

```text
match: marauder, marauders
Means: Barracks-heavy bio pressure, hitting about 5:00
Make: roaches, a queen per base, +1 missile
Now: 4 roaches, keep droning to 60
Scout: their natural at 4:15; count Barracks and Medivacs
```
