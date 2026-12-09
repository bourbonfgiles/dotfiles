"""Check plan cards against real games: verify.py [--fix] <data dir> <plan>...
For every card it can measure (buildings, gas, queens, overlords, pylons, upgrades, army
batches: when the batch's last unit starts, counting the batches before it), the
pros' and ladder players' median start in that matchup (Zerg: only gas-trick games, like
the plans' opener; ladder: Zerg Diamond 3-2, Protoss Platinum) and the fastest 10% of pros.
IMPOSSIBLE: earlier than the pros' fastest 10%. EARLY: earlier than both medians by 5 s+.
LATE: later than both medians by 15 s+. --fix moves a flagged card to the later median, with
those players' median supply then (an early or impossible one from 2:00 never before the
card ahead of it in the build). Overlords and pylons count every such card before them."""
import sys, os, re, json, collections, statistics as st

fix = "--fix" in sys.argv
data, *plans = [a for a in sys.argv[1:] if a != "--fix"]
TT = {u["name"]: u["cost"]["time"] / 22.4 for u in json.load(open(os.path.join(data, "techtree-5.0.17.json")))["Upgrade"]
      if u.get("cost", {}).get("time")}
RACE = {"z": "Zerg", "p": "Protoss", "t": "Terran"}
BAND = {"Zerg": (3150, 3987), "Protoss": (2900, 3300)}
GAS = {"Zerg": "Extractor", "Protoss": "Assimilator"}
HALL = {"Zerg": "Hatchery", "Protoss": "Nexus"}
SUPPLY = {"Zerg": "Overlord", "Protoss": "Pylon"}
BUILD = {"Zerg": 18, "Protoss": 18}  # overlord egg / pylon: born - this = start (pylons are "I": 0)
NTH = {"Natural": 1, "2nd": 1, "3rd": 2, "4th": 3, "5th": 4}
BUILDING = {"Pool": "SpawningPool", "Bane Nest": "BanelingNest", "Roach Warren": "RoachWarren", "Evo": "EvolutionChamber",
            "Hydra Den": "HydraliskDen", "Infestation Pit": "InfestationPit", "Infest. Pit": "InfestationPit", "Spire": "Spire",
            "Lurker Den": "LurkerDenMP", "Gateway": "Gateway", "Cyber Core": "CyberneticsCore", "Stargate": "Stargate",
            "Robo": "RoboticsFacility", "Twilight": "TwilightCouncil", "Forge": "Forge", "Robo Bay": "RoboticsBay",
            "Templar Archives": "TemplarArchive", "Dark Shrine": "DarkShrine", "Fleet Beacon": "FleetBeacon", "Battery": "ShieldBattery"}
MORPH = {"Lair": "Lair", "Hive": "Hive"}
UPGRADE = {"Ling Speed": "zerglingmovementspeed", "Roach Speed": "GlialReconstitution", "+1 Missile": "ZergMissileWeaponsLevel1",
           "+1 Melee": "ZergMeleeWeaponsLevel1", "+1 Carapace": "ZergGroundArmorsLevel1", "Warp Gate": "WarpGateResearch",
           "Blink": "BlinkTech", "Charge": "Charge", "Glaives": "AdeptPiercingAttack", "Storm": "PsiStormTech",
           "+1 Weapons": "ProtossGroundWeaponsLevel1", "+1 Armor": "ProtossGroundArmorsLevel1", "Bane Speed": "CentrificalHooks"}

UNIT_T = {u["name"]: u["cost"]["time"] / 22.4 for u in json.load(open(os.path.join(data, "techtree-5.0.17.json")))["Unit"]
          if u.get("cost", {}).get("time")}
# army cards: label word -> (unit, units per count)
ARMY = {"ling pair": ("Zergling", 2), "Roach": ("Roach", 1), "Bane": ("Baneling", 1), "Ravager": ("Ravager", 1),
        "Hydra": ("Hydralisk", 1), "Stalker": ("Stalker", 1), "Zealot": ("Zealot", 1), "Adept": ("Adept", 1),
        "Immortal": ("Immortal", 1), "Colossus": ("Colossus", 1), "High Templar": ("HighTemplar", 1), "Sentry": ("Sentry", 1)}

def army(label):  # "5 Roaches" -> ("Roach", 5); None if not an army batch
    m = re.match(r"(?:(\d+) )?(ling pair|Roach|Bane|Ravager|Hydra|Stalker|Zealot|Adept|Immortal|Colossus|High Templar|Sentry)(?:e?s)?$", label)
    return (m[2], int(m[1] or 1)) if m else None

def nth(ev, name, n, kinds, after=0, minus=0):
    ts = sorted(e[0] for e in ev if e[1] == name and e[2] in kinds and e[0] >= after)
    return ts[n - 1] - minus if len(ts) >= n else None

def measure(label, k, ev, race):
    """When this game started the card's thing; k = which occurrence of the label in the plan."""
    if label == "Gas trick": return nth(ev, "Extractor", 1, "I")
    m = re.match(r"Gas(?: (\d+))?$", label)
    if m: return nth(ev, GAS[race], int(m[1] or 1), "I", after=30)
    if label == "Overlord" or label == "Pylon":  # the kth such card is the kth one built
        return nth(ev, "Overlord", k, "B", 5, 18) if race == "Zerg" else nth(ev, "Pylon", k, "I")
    m = re.match(r"(?:(\d) )?Queens?(?: (\d+))?$", label)
    if m: return nth(ev, "Queen", int(m[1] or m[2] or 1), "B", minus=36)
    m = re.match(r"(Natural|2nd|3rd|4th|5th) (Hatch|Nexus)$", label)
    if m: return nth(ev, HALL[race], NTH[m[1]], "I")
    if label == "Nexus": return nth(ev, "Nexus", 1, "I")
    m = re.match(r"(.+?)(?: (\d+))?$", label)
    if m and m[1] in BUILDING: return nth(ev, BUILDING[m[1]], int(m[2] or 1), "I")
    if label in MORPH: return nth(ev, MORPH[label], 1, "M")
    if label in UPGRADE: return nth(ev, "UP:" + UPGRADE[label], 1, "U", minus=round(TT[UPGRADE[label]]))
    return None

def sample(rows, race, opp, band=None):
    seen, out = collections.Counter(), []
    for r in rows:
        if r["race"] != race or r["opp"] != opp: continue
        if band and not (r["ver"] != "5.0.16" and band[0] <= (r["mmr"] or 0) < band[1]): continue
        if race == "Zerg" and (nth(r["ev"], "Extractor", 1, "I") or 99) > 25: continue  # gas-trick openers only
        if band:
            seen[r["name"]] += 1
            if seen[r["name"]] > 3: continue
        out.append(r)
    return out

def supply_at(r, t):  # that game's supply at t, from its stats each minute
    pts = sorted((int(m) * 60, v[1]) for m, v in r["stats"].items())
    for (t0, s0), (t1, s1) in zip(pts, pts[1:]):
        if t0 <= t <= t1: return s0 + (s1 - s0) * (t - t0) / (t1 - t0)
    return None

pros = [json.loads(l) for l in open(os.path.join(data, "sides.jsonl"))]
ladder = [json.loads(l) for l in open(os.path.join(data, "tagged.jsonl"))]
fmt = lambda s: f"{int(s) // 60}:{int(s) % 60:02d}"
LINE = re.compile(r"^do(\s+)(\d+):(\d\d)(\s+)(@\d+\s+)?(\w+)\s+(.*)$")
for plan in plans:
    m = re.match(r"([zp])v([ztp])", os.path.basename(plan))
    if not m: continue
    race, opp = RACE[m[1]], RACE[m[2]]
    P, L = sample(pros, race, opp), sample(ladder, race, opp, BAND[race])
    lines = open(plan).read().split("\n")
    cards = sorted(((int(mm[2]) * 60 + int(mm[3]), i, mm) for i, l in enumerate(lines) for mm in [LINE.match(l)] if mm),
                   key=lambda x: (x[0], x[1]))
    k, flags, ok, top, made, army_made = collections.Counter(), [], 0, 0, 0, collections.Counter()
    for t, i, mm in cards:
        label = mm[7]; k[label] += 1
        if mm[6] == "scout": continue
        ar = army(label)
        if ar:  # a batch: when its last unit is started, counting every batch before it
            unit, per = ARMY[ar[0]]; army_made[unit] += ar[1] * per; kk = army_made[unit]
            def unit_start(ev, unit=unit, kk=kk):
                ts = sorted(e[0] for e in ev if e[1] == unit and e[2] in ("B", "M"))
                return ts[kk - 1] - UNIT_T.get(unit, 0) if len(ts) >= kk else None
            hp = [(x, r) for r in P for x in [unit_start(r["ev"])] if x is not None]
            hl = [(x, r) for r in L for x in [unit_start(r["ev"])] if x is not None]
            px = sorted(x for x, _ in hp); lx = sorted(x for x, _ in hl)
        ov = None if ar else re.match(r"(?:(\d+) )?(Overlord|Pylon)s?$", label)
        if ar: pass
        elif ov:  # the next one built, counting every overlord/pylon card before it
            n = made + 1; made += int(ov[1] or 1); key, kk = ov[2], n
        else: key, kk = label, k[label]
        if not ar:
            hp = [(x, r) for r in P for x in [measure(key, kk, r["ev"], race)] if x is not None]
            hl = [(x, r) for r in L for x in [measure(key, kk, r["ev"], race)] if x is not None]
            px = sorted(x for x, _ in hp); lx = sorted(x for x, _ in hl)
        if len(px) < 15 and len(lx) < 15: continue
        pm = st.median(px) if len(px) >= 15 else None; lm = st.median(lx) if len(lx) >= 15 else None
        fast = px[len(px) // 10] if len(px) >= 15 else None
        meds = [x for x in (pm, lm) if x is not None]
        verdict = ("IMPOSSIBLE" if fast is not None and t < fast else "EARLY" if t < min(meds) - 5
                   else "LATE" if t > max(meds) + 15 else "")
        line = (f"{label:16} card {fmt(t)} | pros {fmt(pm) if pm else '  -'} (fastest 10% {fmt(fast) if fast else '-'})"
                f" | ladder {fmt(lm) if lm else '  -'}  {verdict}")
        if verdict:
            flags.append(line)
            if fix:
                src = hp if (pm or 0) >= (lm or 0) else hl
                nt = round(max(meds)); nt = max(nt, top) if t >= 120 and verdict != "LATE" else nt
                at = mm[5] or ""
                if at and t >= 120:  # their median supply when they started it
                    sv = [v for v in (supply_at(r, x) for x, r in src) if v is not None]
                    if sv: at = f"@{round(st.median(sv))} "
                lines[i] = f"do{mm[1]}{fmt(nt)}{mm[4]}{at}{mm[6]} {mm[7]}"; t = nt
        else: ok += 1
        top = max(top, t)
    print(f"== {os.path.basename(plan)}: {ok} cards match real games, {len(flags)} flagged ({len(P)} pro, {len(L)} ladder games)")
    [print("  " + f) for f in flags]
    if fix: open(plan, "w").write("\n".join(lines))
