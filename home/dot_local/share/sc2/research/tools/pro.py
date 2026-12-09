"""Measure pro Zerg replays: one JSON line per game."""
import sys, json, collections, importlib.util, types
imp = types.ModuleType("imp")
def find_module(name, path): return None, f"{path[0]}/{name}.py", None
def load_module(name, fp, path, desc):
    spec = importlib.util.spec_from_file_location(name, path); mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod; spec.loader.exec_module(mod); return mod
imp.find_module, imp.load_module = find_module, load_module
sys.modules.setdefault("imp", imp)
import mpyq
from s2protocol import versions

PROS = ("Serral", "Dark", "Reynor", "Solar", "Rogue")
T = lambda loop: loop / 22.4
txt = lambda b: b.decode(errors="replace") if isinstance(b, bytes) else b
SKIP = ("Larva", "Broodling", "Locust", "Interceptor", "Changeling", "Egg", "CreepTumor", "AdeptPhaseShift",
        "InvisibleTarget", "MULE", "LurkerEgg", "BanelingCocoon", "RavagerCocoon", "BroodLordCocoon", "OverlordCocoon",
        "TransportOverlordCocoon", "Beacon", "KD8Charge", "ParasiticBomb", "DisruptorPhased", "ReleaseInterceptors")
MORPH = {"Lair", "Hive", "GreaterSpire", "Overseer", "Ravager", "LurkerMP", "BroodLord", "Baneling", "Archon",
         "OrbitalCommand", "PlanetaryFortress", "WarpGate", "SiegeTankSieged"}
def one(path):
    arc = mpyq.MPQArchive(path)
    head = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
    v = head["m_version"]; ver = f"{v['m_major']}.{v['m_minor']}.{v['m_revision']}"
    import os, re as _re
    have = sorted(int(m) for m in _re.findall(r"protocol(\d+)\.py", " ".join(os.listdir(os.path.dirname(versions.__file__)))))
    build = v["m_baseBuild"] if v["m_baseBuild"] in have else max([h for h in have if h <= v["m_baseBuild"]] or have)
    proto = versions.build(build)
    det = proto.decode_replay_details(arc.read_file("replay.details"))
    pl = [(txt(p["m_name"]), txt(p["m_race"]), p["m_result"]) for p in det["m_playerList"]]
    if len(pl) != 2: return []
    return [r for r in (side(path, arc, head, det, proto, pl, ver, i) for i, p in enumerate(pl) if p[1] == "Zerg") if r]
def side(path, arc, head, det, proto, pl, ver, i):
    zi = [i]
    me = i + 1; op = 2 if me == 1 else 1
    pro = pl[i][0]
    out = {"file": path.split("/")[-1], "ver": ver, "map": txt(det["m_title"]), "pro": pro,
           "opp": pl[op - 1][0], "opprace": pl[op - 1][1], "win": pl[zi[0]][2] == 1,
           "length": round(T(head["m_elapsedGameLoops"]))}
    stats = {me: [], op: []}; built = {me: [], op: []}; died = {me: [], op: []}; tags = {}
    for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
        k = txt(e["_event"]).split(".")[-1]; t = T(e["_gameloop"])
        if k == "SPlayerStatsEvent" and e["m_playerId"] in stats:
            s = e["m_stats"]; g = lambda x: s["m_scoreValue" + x]
            stats[e["m_playerId"]].append((t, g("WorkersActiveCount"), g("FoodUsed") // 4096, g("FoodMade") // 4096,
                g("MineralsCurrent"), g("VespeneCurrent"), g("MineralsLostArmy") + g("VespeneLostArmy"),
                g("MineralsKilledArmy") + g("VespeneKilledArmy")))
        elif k in ("SUnitBornEvent", "SUnitInitEvent"):
            n = txt(e["m_unitTypeName"]); pid = e["m_controlPlayerId"]
            tags[(e["m_unitTagIndex"], e["m_unitTagRecycle"])] = (pid, n)
            if pid in built and t > 0 and not n.startswith(SKIP): built[pid].append((t, n))
        elif k == "SUnitTypeChangeEvent":
            pid, _ = tags.get((e["m_unitTagIndex"], e["m_unitTagRecycle"]), (None, None))
            n = txt(e["m_unitTypeName"])
            if pid in built and n in MORPH: built[pid].append((t, n))
        elif k == "SUpgradeEvent" and t > 0 and e["m_playerId"] in built:
            n = txt(e["m_upgradeTypeName"])
            if "Spray" not in n: built[e["m_playerId"]].append((t, "UP:" + n))
        elif k == "SUnitDiedEvent":
            pid, n = tags.get((e["m_unitTagIndex"], e["m_unitTagRecycle"]), (None, None))
            if pid in died: died[pid].append((t, n))
    def at(pid, sec):
        r = [x for x in stats[pid] if x[0] <= sec + 5]
        return r[-1] if r else None
    def firsts(pid, names):
        d = {}
        for t, n in sorted(built[pid]):
            for key in names:
                if n == key and key not in d: d[key] = round(t)
        return d
    def nth(pid, name, k):
        ts = sorted(t for t, n in built[pid] if n == name)
        return round(ts[k - 1]) if len(ts) >= k else None
    def count(pid, name, by):
        return sum(1 for t, n in built[pid] if n == name and t <= by)
    for who, pid in (("me", me), ("op", op)):
        out[who + "_workers"] = {m: (at(pid, m * 60) or [0, 0])[1] for m in range(2, 13)}
        out[who + "_supply"] = {m: (at(pid, m * 60) or [0, 0, 0])[2] for m in range(2, 13)}
        out[who + "_bank"] = {m: (at(pid, m * 60) or [0] * 6)[4] for m in range(4, 13)}
        out[who + "_lost"] = {m: (at(pid, m * 60) or [0] * 8)[6] for m in range(3, 13)}
    out["me_first"] = firsts(me, ["SpawningPool", "Extractor", "RoachWarren", "Lair", "EvolutionChamber", "BanelingNest",
        "HydraliskDen", "Spire", "InfestationPit", "Hive", "LurkerDenMP", "UltraliskCavern", "GreaterSpire",
        "SporeCrawler", "SpineCrawler", "NydusNetwork", "Overseer", "SwarmHostMP", "Viper", "Corruptor", "Mutalisk",
        "Roach", "Ravager", "Hydralisk", "Baneling", "Zergling", "LurkerMP", "Infestor", "Ultralisk", "BroodLord", "Queen"])
    out["me_hatch"] = [nth(me, "Hatchery", k) for k in (1, 2, 3, 4)]
    out["me_ups"] = sorted((round(t), n[3:]) for t, n in built[me] if n.startswith("UP:"))
    out["me_spores_by"] = {m: count(me, "SporeCrawler", m * 60) for m in (5, 7, 9)}
    out["me_queens_by"] = {m: count(me, "Queen", m * 60) for m in (3, 4, 5, 6)}
    out["me_evos"] = [nth(me, "EvolutionChamber", k) for k in (1, 2)]
    out["me_units_by"] = {m: dict(collections.Counter(n for t, n in built[me] if t <= m * 60 and n in
        ("Zergling", "Baneling", "Roach", "Ravager", "Hydralisk", "LurkerMP", "Mutalisk", "Corruptor", "Infestor",
         "SwarmHostMP", "Viper", "Ultralisk", "BroodLord", "Queen", "Overseer"))) for m in (5, 6, 7, 8, 10, 12)}
    of = firsts(op, ["Gateway", "Forge", "PhotonCannon", "CyberneticsCore", "Stargate", "TwilightCouncil",
        "RoboticsFacility", "RoboticsBay", "TemplarArchive", "DarkShrine", "FleetBeacon", "ShieldBattery",
        "Barracks", "Factory", "Starport", "Armory", "FusionCore", "GhostAcademy", "EngineeringBay", "Bunker",
        "Hatchery", "SpawningPool", "BanelingNest", "RoachWarren", "Lair", "Spire", "HydraliskDen",
        "VoidRay", "Carrier", "Tempest", "Oracle", "Phoenix", "Colossus", "Immortal", "Disruptor", "HighTemplar",
        "Archon", "DarkTemplar", "SiegeTank", "Thor", "Cyclone", "Hellion", "HellionTank", "WidowMine",
        "Battlecruiser", "Liberator", "Banshee", "Medivac", "Marauder", "Ghost", "Mutalisk", "Baneling", "Roach"])
    out["op_first"] = of
    base = {"Protoss": "Nexus", "Terran": "CommandCenter", "Zerg": "Hatchery"}[pl[op - 1][1]]
    out["op_bases"] = [nth(op, base, k) for k in (1, 2, 3)]
    out["op_counts"] = {m: dict(collections.Counter(n for t, n in built[op] if t <= m * 60 and n in
        ("Gateway", "Stargate", "RoboticsFacility", "Barracks", "Factory", "Starport", "Zealot", "Stalker",
         "Adept", "Sentry", "VoidRay", "Carrier", "Tempest", "Oracle", "Phoenix", "Immortal", "Colossus",
         "Disruptor", "HighTemplar", "Archon", "Marine", "Marauder", "Medivac", "SiegeTank", "Thor", "Cyclone",
         "Hellion", "HellionTank", "WidowMine", "Battlecruiser", "Liberator", "Ghost", "Zergling", "Baneling",
         "Roach", "Ravager", "Mutalisk"))) for m in (5, 7, 9, 12)}
    # First real fight: army lost by either side passes 400.
    ft = next((m for m in range(3, 13) if out["me_lost"][m] + out["op_lost"][m] >= 400), None)
    out["first_fight_min"] = ft
    return out
for p in sys.argv[1:]:
    try:
        for r in one(p) or []: print(json.dumps(r))
    except Exception as ex:
        print(json.dumps({"file": p.split("/")[-1], "error": str(ex)[:120]}))
