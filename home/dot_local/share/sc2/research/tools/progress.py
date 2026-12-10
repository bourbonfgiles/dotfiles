"""Weekly scorecard: progress.py <your games.jsonl> <ladder_full.jsonl> <race> [opponent race]
Numbers that move before MMR does, per week (games over 5 min), with the Diamond / Platinum
median (ladder games, at most 3 a player) as the bar. Input rows come from full.py / dated.py.
  wk6    workers at 6:00                  bank   average unspent minerals+gas, 4:00-8:00
  SQ     spending quotient, 3:00-10:00    block  seconds supply blocked, 2:00-8:00
  3rd    third base started               army8  army value at 8:00
  trade  army value killed / lost by 10:00"""
import sys, os, json, math, datetime, collections, statistics as st

mine, ladder, race, *rest = sys.argv[1:]
opp = rest[0] if rest else None
me = open(os.path.expanduser("~/.local/state/sc2/me")).read().strip()
BAND = {"Zerg": (3150, 3987), "Protoss": (2900, 3300)}[race]
HALL = {"Zerg": "Hatchery", "Protoss": "Nexus"}[race]

def at(g, t, i):
    rows = [r for r in g["stats"] if r[0] <= t]
    return rows[-1][i] if rows and g["stats"][-1][0] >= t else None

def card(g):
    s = g["stats"]
    span = [r for r in s if 180 <= r[0] <= 600]
    bank = [r[4] + r[5] for r in s if 240 <= r[0] <= 480]
    sq = None
    if len(span) > 5:
        inc = st.mean(r[6] + r[7] for r in span); un = st.mean(r[4] + r[5] for r in span)
        sq = 35 * (0.00137 * inc - math.log(max(un, 1))) + 240
    halls = sorted(t for t, n, k in g["ev"] if n == HALL and k == "I")
    k10, l10 = at(g, 600, 10), at(g, 600, 9)
    return {"wk6": at(g, 360, 1), "SQ": sq, "bank": st.mean(bank) if bank else None,
            "block": sum(b[0] - a[0] for a, b in zip(s, s[1:]) if 120 <= a[0] < 480 and a[2] >= a[3] and a[3] < 200),
            "3rd": halls[1] if len(halls) > 1 else None, "army8": at(g, 480, 8),
            "trade": k10 / l10 if k10 is not None and l10 else None}

def keep(g, mmr_band=None):
    if "error" in g or g["race"] != race or g["ver"] == "5.0.16" or g["length"] < 300: return False
    if opp and g["opp"] != opp: return False
    return mmr_band is None or (mmr_band[0] <= (g["mmr"] or 0) < mmr_band[1])

def med(xs):
    xs = [x for x in xs if x is not None]
    return st.median(xs) if xs else None

COLS = ["wk6", "SQ", "bank", "block", "3rd", "army8", "trade"]
FMT = {"3rd": lambda v: f"{int(v) // 60}:{int(v) % 60:02d}", "trade": lambda v: f"{v:.2f}"}
def line(label, gs, bar=False):
    cs = [card(g) for g in gs]
    cells = []
    for c in COLS:
        v = med(x[c] for x in cs)
        cells.append(f"{'-' if v is None else FMT.get(c, lambda v: str(round(v)))(v):>6}")
    win = "" if bar else f"{round(100 * sum(g['win'] for g in gs) / len(gs)):3}%"
    print(f"{label:22} {len(gs):3} {win:>4} " + " ".join(cells))

seen, bench = collections.Counter(), []
for l in open(ladder):
    g = json.loads(l)
    if keep(g, BAND):
        seen[g["name"]] += 1
        if seen[g["name"]] <= 3: bench.append(g)
games, paths = [], set()
for l in open(mine):
    g = json.loads(l)
    if keep(g) and me in g["name"] and g.get("date") and (g["path"], g["name"]) not in paths:
        paths.add((g["path"], g["name"])); games.append(g)
weeks = collections.defaultdict(list)
for g in games:
    d = datetime.datetime.fromisoformat(g["date"]).date()
    weeks[d - datetime.timedelta(days=d.weekday())].append(g)
print(f"{race} vs {opp or 'all'}: week of {'games':>9} win " + " ".join(f"{c:>6}" for c in COLS))
for w in sorted(weeks): line(str(w), weeks[w])
line("Diamond bar" if race == "Zerg" else "Platinum bar", bench, True)
