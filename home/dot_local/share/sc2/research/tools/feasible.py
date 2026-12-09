"""Make plan cards possible: feasible.py [--fix] <plan>...
Each card is a separate pro median, so together they can ask for the impossible
(queens before the pool is done). This moves a card to when its requirement is
finished (build times in real seconds, 5.0.17). Overlord cards are left alone: they come
from when players start them (overlords.py). Keeps numbered cards in order (Gas 5
before Gas 6), merges overlord cards at the same time, and lifts a card whose supply
is below an earlier card's (pro medians come from different games). Prints each change."""
import sys, re, collections

BUILD = {"pool": 46, "gas": 21, "hatch": 71, "lair": 57, "hive": 71, "evo": 25, "warren": 39,
         "nest": 43, "den": 29, "pit": 36, "spire": 71, "pylon": 18, "gateway": 46, "core": 36,
         "stargate": 43, "robo": 46, "twilight": 36, "forge": 32, "robobay": 46, "archives": 36}
# (label pattern, what the card builds or None, requirements)
RULES = [
    (r"^Gas trick", None, []), (r"^Gas\b", "gas", []), (r"^Pool", "pool", []),
    (r"^(Natural|3rd Hatch|4th Hatch|Macro Hatch)", None, []),
    (r"Queen", None, ["pool"]), (r"^Ling Speed", None, ["pool", "gas+50"]),
    (r"ling pair", None, ["pool"]), (r"^Bane Nest", "nest", ["pool"]), (r"Banes?\b", None, ["nest"]),
    (r"^Roach Warren", "warren", ["pool"]), (r"^Roach Speed", None, ["lair", "warren"]),
    (r"Roach(es)?\b", None, ["warren"]), (r"Ravager", None, ["warren"]),
    (r"^Lair", "lair", ["pool"]), (r"^Evo", "evo", []), (r"^\+\d", None, ["evo"]),
    (r"^Spore", None, ["pool"]), (r"^Spine", None, ["pool"]),
    (r"^Hydra Den", "den", ["lair"]), (r"Hydra", None, ["den"]), (r"^Infestation Pit", "pit", ["lair"]),
    (r"^Hive", "hive", ["pit"]), (r"^Spire", "spire", ["lair"]),
    (r"^Pylon", "pylon", []), (r"^Forge", "forge", ["pylon"]), (r"Cannon", None, ["forge"]),
    (r"^Gateway", "gateway", ["pylon"]), (r"^Cyber Core", "core", ["gateway"]),
    (r"^Warp Gate", None, ["core"]), (r"^Stargate", "stargate", ["core"]), (r"^Robo Bay", "robobay", ["robo"]),
    (r"^Robo", "robo", ["core"]), (r"^Twilight", "twilight", ["core"]), (r"^Templar Archives", "archives", ["twilight"]),
    (r"^(Blink|Charge|Glaives)", None, ["twilight"]), (r"^Battery", None, ["core"]),
    (r"Oracle", None, ["stargate"]), (r"Void Ray", None, ["stargate"]),
    (r"(Observer|Immortal)", None, ["robo"]), (r"(Colossus|Disruptor)", None, ["robobay"]),
    (r"(Storm|High Templar)", None, ["archives"]), (r"(Stalker|Adept|Sentry)", None, ["core"]),
]
LINE = re.compile(r"^do(\s+)(\d+):(\d\d)(\s+)(?:@(\d+)\s+)?(\w+)\s+(.*)$")
fmt = lambda s: f"{s // 60}:{s % 60:02d}"

def run(plan, fix):
    lines = open(plan).read().split("\n")
    cards = []
    for i, l in enumerate(lines):
        m = LINE.match(l)
        if m: cards.append({"i": i, "t": int(m[2]) * 60 + int(m[3]), "at": int(m[5]) if m[5] else None,
                            "icon": m[6], "label": m[7], "m": m})
    cards.sort(key=lambda c: c["t"])
    ready, changes = {}, []
    for c in cards:
        if c["icon"] in ("scout", "overlord"): continue
        for pat, makes, needs in RULES:
            if re.search(pat, c["label"]):
                earliest = 0
                for n in needs:
                    k, _, extra = n.partition("+")
                    if k in ready: earliest = max(earliest, ready[k] + int(extra or 0))
                if c["t"] < earliest:
                    changes.append(f"{c['label']}: {fmt(c['t'])} → {fmt(earliest)}"); c["t"] = earliest
                if makes and makes not in ready: ready[makes] = c["t"] + BUILD[makes]
                break
    # numbered cards in order (Gas 6 after Gas 5: their medians come from different games)
    series = collections.defaultdict(list)
    for c in cards:
        m = re.match(r"(Gas|Queen) (\d+)$", c["label"])
        if m: series[m[1]].append((int(m[2]), c))
    for name, cs in series.items():
        prev = 0
        for n, c in sorted(cs, key=lambda x: x[0]):
            if c["t"] < prev:
                changes.append(f"{c['label']}: {fmt(c['t'])} → {fmt(prev)} (after {name} {n - 1})"); c["t"] = prev
            prev = c["t"]
    # supply only goes up card to card (a gas or a building eats a drone: 2 down is fine)
    top, back = 0, []
    for c in sorted(cards, key=lambda c: c["t"]):
        if not c["at"] or c["icon"] == "overlord": continue
        if c["at"] < top - 2:
            back.append(f"{c['label']} @{c['at']} at {fmt(c['t'])}, after @{top}: now @{top}")
            c["at"] = top; c["m"] = LINE.match(f"do{c['m'][1]}{fmt(c['t'])}{c['m'][4]}@{top} {c['icon']} {c['label']}")
        top = max(top, c["at"])
    for c in cards:
        m = c["m"]; lines[c["i"]] = f"do{m[1]}{fmt(c['t'])}{m[4]}" + (f"@{m[5]} " if m[5] else "") + f"{m[6]} {m[7]}"
    seen = {}  # overlord cards at the same time become one ("4 Overlords")
    for i, l in enumerate(lines):
        m = re.match(r"do\s+(\d+:\d\d)\s+(@\d+\s+)?overlord\s+(?:(\d+) )?Overlords?$", l)
        if not m: continue
        if m[1] in seen:
            j, n = seen[m[1]]; n += int(m[3] or 1); seen[m[1]] = (j, n)
            lines[j] = f"do {m[1]} {m[2] or ''}overlord {n} Overlords"; lines[i] = None
            changes.append(f"Overlords at {m[1]}: merged into {n}")
        else: seen[m[1]] = (i, int(m[3] or 1))
    lines = [l for l in lines if l is not None]
    print(f"== {plan.rsplit('/', 1)[-1]}: {len(changes)} changes"); [print("  " + x) for x in changes]
    [print("  supply lifted: " + x) for x in back]
    if fix: open(plan, "w").write("\n".join(lines))

fix = "--fix" in sys.argv
for p in [a for a in sys.argv[1:] if a != "--fix"]: run(p, fix)
