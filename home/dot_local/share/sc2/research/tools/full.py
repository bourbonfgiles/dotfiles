"""Every player's macro stats, one JSON line each: full.py <replay dir>... > out.jsonl
Stats every 10 s (workers, supply, bank, income, army value, trades), APM from game
events, town hall / tech / queen timings. For "what do I do better than my MMR"."""
import sys, json, os, re, glob, multiprocessing, io, contextlib
saved = list(sys.argv); sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.dirname(__file__))
with contextlib.redirect_stdout(io.StringIO()):
    import pro
from pro import mpyq, versions, txt, T

HALLS = {"Hatchery", "Nexus", "CommandCenter"}
TECH = {"SpawningPool", "Extractor", "Lair", "Hive", "RoachWarren", "BanelingNest", "EvolutionChamber", "Spire",
        "HydraliskDen", "InfestationPit", "LurkerDenMP", "Gateway", "Assimilator", "CyberneticsCore", "TwilightCouncil",
        "RoboticsFacility", "Stargate", "Forge", "TemplarArchive", "DarkShrine", "RoboticsBay", "FleetBeacon"}
ACTIONS = ("SCmdEvent", "SSelectionDeltaEvent", "SControlGroupUpdateEvent", "SCmdUpdateTargetPointEvent",
           "SCmdUpdateTargetUnitEvent")

def one(path):
    try:
        arc = mpyq.MPQArchive(path)
        head = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
        v = head["m_version"]
        have = sorted(int(m) for m in re.findall(r"protocol(\d+)\.py", " ".join(os.listdir(os.path.dirname(versions.__file__)))))
        b = v["m_baseBuild"]; proto = versions.build(b if b in have else max([h for h in have if h <= b] or have))
        det = proto.decode_replay_details(arc.read_file("replay.details"))
        pl = det["m_playerList"]
        if len(pl) != 2 or any(p.get("m_control") != 2 for p in pl): return []
        init = proto.decode_replay_initdata(arc.read_file("replay.initData"))
        lobby = init["m_syncLobbyState"]; users = lobby["m_userInitialData"]
        slot_user = {s["m_workingSetSlotId"]: s["m_userId"] for s in lobby["m_lobbyState"]["m_slots"] if s.get("m_userId") is not None}
        uid = [slot_user.get(p["m_workingSetSlotId"]) for p in pl]
        if None in uid: return []
        length = T(head["m_elapsedGameLoops"])
        st = {1: [], 2: []}; ev = {1: [], 2: []}; tags = {}
        for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
            k = txt(e["_event"]).split(".")[-1]; t = T(e["_gameloop"])
            if k == "SPlayerStatsEvent" and e["m_playerId"] in st:
                s = e["m_stats"]
                st[e["m_playerId"]].append([round(t), s["m_scoreValueWorkersActiveCount"], s["m_scoreValueFoodUsed"] // 4096,
                    s["m_scoreValueFoodMade"] // 4096, s["m_scoreValueMineralsCurrent"], s["m_scoreValueVespeneCurrent"],
                    s["m_scoreValueMineralsCollectionRate"], s["m_scoreValueVespeneCollectionRate"],
                    s["m_scoreValueMineralsUsedCurrentArmy"] + s["m_scoreValueVespeneUsedCurrentArmy"],
                    s["m_scoreValueMineralsLostArmy"] + s["m_scoreValueVespeneLostArmy"],
                    s["m_scoreValueMineralsKilledArmy"] + s["m_scoreValueVespeneKilledArmy"]])
            elif k in ("SUnitBornEvent", "SUnitInitEvent"):
                pid = e["m_controlPlayerId"]; n = txt(e["m_unitTypeName"])
                tags[(e["m_unitTagIndex"], e["m_unitTagRecycle"])] = pid
                if pid in ev and t > 0 and (n in HALLS or n in TECH or n == "Queen"): ev[pid].append((round(t), n, k[5]))
            elif k == "SUnitTypeChangeEvent":
                pid = tags.get((e["m_unitTagIndex"], e["m_unitTagRecycle"])); n = txt(e["m_unitTypeName"])
                if pid in ev and n in TECH: ev[pid].append((round(t), n, "M"))
            elif k == "SUpgradeEvent" and e["m_playerId"] in ev and t > 0:
                n = txt(e["m_upgradeTypeName"])
                if not n.startswith(("Spray", "Reward", "GameHeart")): ev[e["m_playerId"]].append((round(t), "UP:" + n, "U"))
        acts = {}
        for e in proto.decode_replay_game_events(arc.read_file("replay.game.events")):
            if txt(e["_event"]).split(".")[-1] in ACTIONS:
                u = e["_userid"]["m_userId"]; acts[u] = acts.get(u, 0) + 1
        out = []
        for i, p in enumerate(pl):
            u = users[uid[i]] if uid[i] < len(users) else {}
            out.append({"file": os.path.basename(path), "ver": f"{v['m_major']}.{v['m_minor']}.{v['m_revision']}",
                "name": txt(p["m_name"]), "race": txt(p["m_race"]), "opp": txt(pl[1 - i]["m_race"]),
                "mmr": u.get("m_scaledRating"), "win": p["m_result"] == 1, "length": round(length),
                "apm": round(acts.get(uid[i], 0) / (length / 60), 1) if length > 60 else None,
                "stats": st[i + 1], "ev": ev[i + 1]})
        return out
    except Exception as ex: return [{"file": os.path.basename(path), "error": str(ex)[:120]}]

if __name__ == "__main__":
    files = []
    for d in saved[1:]: files += glob.glob(d + "/*.SC2Replay")
    with multiprocessing.Pool(8) as p:
        for rs in p.imap_unordered(one, files, 4):
            for r in rs: print(json.dumps(r), flush=True)
