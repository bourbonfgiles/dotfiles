"""Compare one player against ladder players of the same race near their MMR.
compare.py <me.jsonl> <ladder.jsonl> <name> <race> <mmr> [window]
Per stat: your median, the peers' median, and where your median sits among the
peers' games (percentile; for "lower is better" stats, higher = better too)."""
import sys, json, math, statistics as st

def load(path):
    for l in open(path):
        r = json.loads(l)
        if "error" in r or r.get("length", 0) < 240 or not r["stats"]: continue
        s = r["stats"]
        if s[0][1] + 0 < 12 and max(x[1] for x in s[:2]) < 12: continue      # 8-worker custom games
        yield r

def at(s, t):
    best = None
    for x in s:
        if x[0] <= t + 3: best = x
    return best if best and s[-1][0] >= t - 3 else None

def first(ev, names, n=1, kind=None):
    ts = sorted(t for t, u, k in ev if u in names and (kind is None or k == kind))
    return ts[n - 1] if len(ts) >= n else None

def metrics(r):
    s, ev, L = r["stats"], r["ev"], r["length"]
    m = {}
    for mm in (3, 4, 5, 6, 7, 8, 10):
        x = at(s, mm * 60)
        if x: m[f"workers {mm}:00"] = x[1]
    for mm in (4, 6, 8, 10):
        x = at(s, mm * 60)
        if x:
            m[f"income {mm}:00 (min+gas/min)"] = x[6] + x[7]
            m[f"army supply {mm}:00"] = x[2] - x[1]
            m[f"army value {mm}:00"] = x[8]
            m[f"total supply {mm}:00"] = x[2]
    w = [x for x in s if 180 <= x[0] <= 480]
    if w and L >= 480:
        m["bank 3-8 min (avg unspent)~"] = st.mean(x[4] + x[5] for x in w)
        m["supply blocked 3-8 min (s)~"] = 160 / 22.4 * sum(1 for x in w if x[2] >= x[3] and x[3] < 200)
    g = [x for x in s if x[0] > 0]
    if len(g) > 10:
        inc = st.mean(x[6] + x[7] for x in g); un = st.mean(x[4] + x[5] for x in g)
        if un > 0: m["spending quotient"] = 35 * (0.00137 * inc - math.log(un)) + 240
    for mm in (6, 8, 10):
        x = at(s, mm * 60)
        if x and x[9] + x[10] > 0: m[f"army trade by {mm}:00 (killed share %)"] = 100 * x[10] / (x[9] + x[10])
    if r.get("apm"): m["APM"] = r["apm"]
    halls = {"Hatchery", "Nexus", "CommandCenter"}
    for n, lab in ((1, "2nd base"), (2, "3rd base"), (3, "4th base")):
        t = first(ev, halls, n, "I")
        if t: m[f"{lab} time (s)~"] = t
    gas = first(ev, {"Extractor", "Assimilator"}, 1, "I")
    if gas: m["first gas (s)~"] = gas
    if r["race"] == "Zerg":
        for mm in (4, 6, 8):
            m[f"queens by {mm}:00"] = sum(1 for t, u, k in ev if u == "Queen" and t <= mm * 60)
        for lab, names in (("pool", {"SpawningPool"}), ("lair", {"Lair"}), ("evo", {"EvolutionChamber"})):
            t = first(ev, names)
            if t: m[f"{lab} time (s)~"] = t
        t = first(ev, {"UP:zerglingmovementspeed"})
        if t: m["ling speed done (s)~"] = t
    else:
        for lab, names in (("core", {"CyberneticsCore"}), ("twilight", {"TwilightCouncil"}), ("forge", {"Forge"})):
            t = first(ev, names)
            if t: m[f"{lab} time (s)~"] = t
        t = first(ev, {"UP:WarpGateResearch"})
        if t: m["warpgate done (s)~"] = t
    up = [t for t, u, k in ev if k == "U" and re.search(r"(Weapons|Armors|Missile|Melee|Ground|Shields).*Level1", u)]
    if up: m["first +1 done (s)~"] = min(up)
    m["game length (s)"] = L
    return m

import re
me_path, lad_path, name, race, mmr = sys.argv[1:6]; mmr = int(mmr); win = int(sys.argv[6]) if len(sys.argv) > 6 else 250
mine = [r for r in load(me_path) if name in r["name"] and r["race"] == race]
peers = [r for r in load(lad_path) if r["race"] == race and r.get("mmr") and abs(int(r["mmr"]) - mmr) <= win and name not in r["name"]]
M = [metrics(r) for r in mine]; P = [metrics(r) for r in peers]
print(f"{race}: you {len(mine)} games ({sum(r['win'] for r in mine)} wins), peers {len(peers)} games "
      f"({len({r['name'] for r in peers})} players, MMR {mmr - win}-{mmr + win})")
print(f"{'stat':44} {'you':>8} {'peers':>8} {'you beat':>9} {'n':>9}")
keys = []
for m in M + P:
    for k in m:
        if k not in keys: keys.append(k)
for k in keys:
    a = [m[k] for m in M if k in m]; b = [m[k] for m in P if k in m]
    if len(a) < 5 or len(b) < 10: continue
    ya, pb = st.median(a), st.median(b)
    lower = k.endswith("~")
    beat = 100 * sum((x > ya) if lower else (x < ya) for x in b) / len(b)
    print(f"{k.rstrip('~'):44} {ya:8.1f} {pb:8.1f} {beat:8.0f}% {len(a):4}/{len(b):<4}" + ("  (lower is better)" if lower and 'time' not in k and 'done' not in k and 'gas' not in k else ""))
