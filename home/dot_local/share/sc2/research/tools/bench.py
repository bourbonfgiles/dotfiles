import sys, collections; sys.path.insert(0, sys.argv[1])
from load import *
rs = load(sys.argv[2]); race, lo, hi = sys.argv[3], int(sys.argv[4]), int(sys.argv[5])
x = [r for r in rs if r["race"] == race and lo <= (r["mmr"] or 0) < hi]
seen = collections.Counter(); y = []
for r in x:
    seen[r["name"]] += 1
    if seen[r["name"]] <= 3: y.append(r)
print(f"{race} {lo}-{hi}: {len(y)} games, {len(seen)} players")
for m in range(3, 9):
    k = str(m); h = [r for r in y if k in r["stats"] and r["length"] >= m * 60 + 30]
    md = lambda v: sorted(v)[len(v) // 2] if v else None
    w = [r["stats"][k][0] for r in h]; a = [r["stats"][k][1] - r["stats"][k][0] for r in h]
    q = [count(r, "Queen", m * 60) for r in h]
    b = [1 + sum(1 for t, n, kd in r["ev"] if n in ("Hatchery", "Nexus", "CommandCenter") and kd == "I" and t <= m * 60) for r in h]
    print(f"  {m}:00 n={len(h)} workers {md(w)} army {md(a)} queens {md(q)} bases {md(b)}")
