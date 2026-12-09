"""Summarise a StarCraft II replay: players, 30 s stats and both build orders.

python3 replay.py <file.SC2Replay>, with Blizzard's s2protocol installed
(pip install s2protocol in a venv). Times are game time, as the panel shows.
"""
import collections, importlib.util, sys, types

# s2protocol still imports imp, which Python 3.12 removed.
imp = types.ModuleType("imp")
def find_module(name, path): return None, f"{path[0]}/{name}.py", None
def load_module(name, fp, path, desc):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec); sys.modules[name] = mod
    spec.loader.exec_module(mod); return mod
imp.find_module, imp.load_module = find_module, load_module
sys.modules.setdefault("imp", imp)

import mpyq
from s2protocol import versions

SKIP = ("Larva", "Broodling", "Locust", "Interceptor", "Changeling", "Egg", "CreepTumor",
        "AdeptPhaseShift", "InvisibleTarget", "MULE", "Drone", "Probe", "SCV")
MORPHS = {"Lair", "Hive", "GreaterSpire", "Overseer", "Ravager", "LurkerMP", "BroodLord",
          "Baneling", "Archon", "OrbitalCommand", "PlanetaryFortress"}

arc = mpyq.MPQArchive(sys.argv[1])
head = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
proto = versions.build(head["m_version"]["m_baseBuild"])
details = proto.decode_replay_details(arc.read_file("replay.details"))
text = lambda b: b.decode() if isinstance(b, bytes) else b
clock = lambda loop: f"{int(loop / 22.4) // 60}:{int(loop / 22.4) % 60:02d}"

print("map", text(details["m_title"]), "length", clock(head["m_elapsedGameLoops"]))
for i, p in enumerate(details["m_playerList"], 1):
    print("player", i, text(p["m_name"]), text(p["m_race"]), {1: "win", 2: "loss"}.get(p["m_result"], "?"))

units, built, stats = {}, collections.defaultdict(list), collections.defaultdict(list)
for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
    kind, loop = text(e["_event"]).split(".")[-1], e["_gameloop"]
    if kind == "SPlayerStatsEvent":
        s = e["m_stats"]; v = lambda k: s["m_scoreValue" + k]
        stats[e["m_playerId"]].append((loop, v("WorkersActiveCount"), v("FoodUsed") // 4096,
            v("FoodMade") // 4096, v("MineralsCurrent"), v("VespeneCurrent"),
            v("MineralsLostArmy") + v("VespeneLostArmy"), v("MineralsKilledArmy") + v("VespeneKilledArmy")))
    elif kind in ("SUnitBornEvent", "SUnitInitEvent"):
        name, pid = text(e["m_unitTypeName"]), e["m_controlPlayerId"]
        units[e["m_unitTagIndex"], e["m_unitTagRecycle"]] = pid
        if pid and loop and not name.startswith(SKIP):
            built[pid].append((loop, name))
    elif kind == "SUnitTypeChangeEvent" and loop:
        name = text(e["m_unitTypeName"]); pid = units.get((e["m_unitTagIndex"], e["m_unitTagRecycle"]))
        if pid and name in MORPHS: built[pid].append((loop, name))
    elif kind == "SUpgradeEvent" and loop and "Spray" not in text(e["m_upgradeTypeName"]):
        built[e["m_playerId"]].append((loop, "upgrade " + text(e["m_upgradeTypeName"])))

for pid in sorted(stats):
    print(f"\n== player {pid}: time, workers, supply/cap, minerals, gas, army lost, army killed")
    for r in stats[pid]:
        if int(r[0] / 22.4) % 30 < 10: print(clock(r[0]), r[1], f"{r[2]}/{r[3]}", *r[4:])
    print(f"== player {pid}: built (units grouped)")
    rows = collections.Counter(); order = []
    for loop, name in sorted(built[pid]):
        key = (clock(loop // 224 * 224), name)  # 10 s buckets
        if key not in rows: order.append(key)
        rows[key] += 1
    for t, name in order: print(t, name + (f" x{rows[t, name]}" if rows[t, name] > 1 else ""))
