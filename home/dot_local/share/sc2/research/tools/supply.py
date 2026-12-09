"""Label cards with the supply you'll have: supply.py [--fix] <data dir> <plan>...
From 2:00, each card's @supply becomes the median supply of ladder players of your race at
the card's time (Zerg Diamond 3-2, MMR 3150-3987; Protoss Platinum, 2900-3300; all
matchups, at most 3 games a player). One scale for every card, so supply only rises card
to card. The opener before 2:00 keeps its build-order supply. Run after verify.py."""
import sys, os, re, json, collections, statistics as st

fix = "--fix" in sys.argv
data, *plans = [a for a in sys.argv[1:] if a != "--fix"]
RACE = {"z": "Zerg", "p": "Protoss"}
BAND = {"Zerg": (3150, 3987), "Protoss": (2900, 3300)}
LINE = re.compile(r"^do(\s+)(\d+):(\d\d)(\s+)@(\d+)(\s+.*)$")
ladder = [json.loads(l) for l in open(os.path.join(data, "tagged.jsonl"))]

def curve(race):
    lo, hi = BAND[race]; seen = collections.Counter(); by = collections.defaultdict(list)
    for r in ladder:
        if r["race"] == race and r["ver"] != "5.0.16" and lo <= (r["mmr"] or 0) < hi:
            seen[r["name"]] += 1
            if seen[r["name"]] > 3: continue
            for m, v in r["stats"].items():
                if int(m) * 60 + 30 <= r["length"]: by[int(m) * 60].append(v[1])
    c, top = [], 0
    for t in sorted(by):
        if len(by[t]) >= 30: top = max(top, st.median(by[t])); c.append((t, top))
    return c

def at(c, t):
    for (t0, s0), (t1, s1) in zip(c, c[1:]):
        if t0 <= t <= t1: return s0 + (s1 - s0) * (t - t0) / (t1 - t0)
    (t0, s0), (t1, s1) = c[-4], c[-1]  # past the data: the last 3 minutes' slope
    return s1 + (t - t1) * (s1 - s0) / (t1 - t0)

for plan in plans:
    m = re.match(r"([zp])v[ztp]", os.path.basename(plan))
    if not m: continue
    c = curve(RACE[m[1]]); out, n = [], 0
    for l in open(plan).read().split("\n"):
        mm = LINE.match(l)
        if mm and int(mm[2]) * 60 + int(mm[3]) >= 120:
            s = min(200, round(at(c, int(mm[2]) * 60 + int(mm[3]))))
            if s != int(mm[5]): n += 1
            l = f"do{mm[1]}{mm[2]}:{mm[3]}{mm[4]}@{s}{mm[6]}"
        out.append(l)
    print(f"{os.path.basename(plan)}: {n} supply labels changed")
    if fix: open(plan, "w").write("\n".join(out))
