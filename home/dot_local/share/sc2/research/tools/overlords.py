"""Overlord cards for a Zerg plan, from when players start each overlord (born - 18 s):
overlords.py <data dir> <opp> > cards. The nth overlord goes at Diamond 3-2 players' median
start and their median supply then (overlords follow your own supply growth, which is
theirs, not the pros'); where fewer than 15 games of the matchup made it, all Diamond Zerg
games; then the pros'. One card each to 4:00, then one card per 30 s ("2 Overlords"), to 8:30.
The first stays at 15 supply (the opener's 15 overlord, after the gas trick)."""
import json, sys, os, collections, statistics as st

data, opp = sys.argv[1], sys.argv[2]

def starts(ev):
    return sorted(e[0] - 18 for e in ev if e[1] == "Overlord" and e[2] == "B" and e[0] > 5)

def supply_at(stats, t):
    pts = sorted((int(m) * 60, v[1]) for m, v in stats.items())
    for (t0, s0), (t1, s1) in zip(pts, pts[1:]):
        if t0 <= t <= t1: return s0 + (s1 - s0) * (t - t0) / (t1 - t0)
    return None

def nth(games, n):  # (median start, median supply then) of the nth overlord, games that made it
    xs = [(o[n - 1], supply_at(r["stats"], o[n - 1])) for r in games for o in [starts(r["ev"])] if len(o) >= n]
    if len(xs) < 15: return None
    return st.median(x[0] for x in xs), st.median(x[1] for x in xs if x[1] is not None)

pros = [r for r in map(json.loads, open(os.path.join(data, "sides.jsonl"))) if r["race"] == "Zerg" and r["opp"] == opp]
seen = collections.Counter(); every = []
for r in map(json.loads, open(os.path.join(data, "tagged.jsonl"))):
    if r["race"] == "Zerg" and r["ver"] != "5.0.16" and 3150 <= (r["mmr"] or 0) < 3987:
        seen[r["name"]] += 1
        if seen[r["name"]] <= 3: every.append(r)
ladder = [r for r in every if r["opp"] == opp]

cards, n = [], 1
while True:
    p, d = nth(pros, n), nth(ladder, n) or nth(every, n)
    if not p and not d: break
    t, s = d or p
    if t > 510: break
    cards.append((round(t), 15 if n == 1 else round(s)))
    n += 1
out, i = [], 0
while i < len(cards):
    t, s = cards[i]; k = 1
    if t >= 240:
        while i + k < len(cards) and cards[i + k][0] < t // 30 * 30 + 30: k += 1
    out.append(f"do {t // 60}:{t % 60:02d} @{s} overlord {k} Overlords" if k > 1 else f"do {t // 60}:{t % 60:02d} @{s} overlord Overlord")
    i += k
print("\n".join(out))
