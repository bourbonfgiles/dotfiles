"""Overlord cards for the Zerg plans: pro overlord starts (born - 18 s) in 30 s windows
from 2:30, as `do m:ss @supply overlord N Overlords`. overlords.py <sides.jsonl> <opp>"""
import json, ast, sys, statistics as st
L = lambda x: ast.literal_eval(x) if isinstance(x, str) else x
g = []
for l in open(sys.argv[1]):
    r = json.loads(l)
    if r['race'] != 'Zerg' or r['opp'] != sys.argv[2]: continue
    s = {int(k): v for k, v in L(r['stats']).items()}
    g.append((max(s) * 60, sorted(t - 18 for t, u, k in L(r['ev']) if u == 'Overlord' and k == 'B' and t > 1), s))
cum = lambda t: st.median([sum(1 for x in o if x <= t) for last, o, s in g if last >= t])
sup = {m: st.median([s[m][1] for last, o, s in g if m in s]) for m in range(0, 11)}
food = lambda t: sup[int(t // 60)] + (sup[int(t // 60) + 1] - sup[int(t // 60)]) * (t % 60) / 60
for t in range(150, 510, 30):
    n = round(cum(t + 30) - cum(t))
    if n: print(f"do {t // 60}:{t % 60:02d} @{round(food(t))} overlord {n} Overlord{'s' if n > 1 else ''}")
