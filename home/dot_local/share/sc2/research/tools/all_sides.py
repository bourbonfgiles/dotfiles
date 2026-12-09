import sys, json, os, re, glob, multiprocessing, io, contextlib
saved = list(sys.argv); sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.dirname(__file__))
with contextlib.redirect_stdout(io.StringIO()):
    import pro
from pro import mpyq, versions, txt, T
def one(path):
    try:
        arc = mpyq.MPQArchive(path)
        head = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
        v = head["m_version"]
        if f"{v['m_major']}.{v['m_minor']}.{v['m_revision']}" == "5.0.16": return []
        have = sorted(int(m) for m in re.findall(r"protocol(\d+)\.py", " ".join(os.listdir(os.path.dirname(versions.__file__)))))
        b = v["m_baseBuild"]; proto = versions.build(b if b in have else max([h for h in have if h <= b] or have))
        det = proto.decode_replay_details(arc.read_file("replay.details"))
        pl = [(txt(p["m_race"]), p["m_result"]) for p in det["m_playerList"]]
        if len(pl) != 2: return []
        ev = {1: [], 2: []}; st = {1: {}, 2: {}}; tags = {}
        for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
            k = txt(e["_event"]).split(".")[-1]; t = T(e["_gameloop"])
            if t > 720: break
            if k == "SPlayerStatsEvent" and e["m_playerId"] in st:
                s = e["m_stats"]; m = round(t / 60, 2)
                if abs(t - 60 * round(t / 60)) < 6:
                    st[e["m_playerId"]][str(round(t / 60))] = [s["m_scoreValueWorkersActiveCount"], s["m_scoreValueFoodUsed"] // 4096]
            elif k in ("SUnitBornEvent", "SUnitInitEvent"):
                pid = e["m_controlPlayerId"]; n = txt(e["m_unitTypeName"])
                tags[(e["m_unitTagIndex"], e["m_unitTagRecycle"])] = pid
                if pid in ev and t > 0: ev[pid].append((round(t), n, k[5]))  # B born / I init
            elif k == "SUnitTypeChangeEvent":
                pid = tags.get((e["m_unitTagIndex"], e["m_unitTagRecycle"]))
                if pid in ev: ev[pid].append((round(t), txt(e["m_unitTypeName"]), "M"))
            elif k == "SUpgradeEvent" and e["m_playerId"] in ev and t > 0:
                n = txt(e["m_upgradeTypeName"])
                if not n.startswith(("Spray", "Reward", "GameHeart")): ev[e["m_playerId"]].append((round(t), "UP:" + n, "U"))
        return [{"race": pl[i][0], "opp": pl[1 - i][0], "win": pl[i][1] == 1, "ev": ev[i + 1], "stats": st[i + 1]} for i in range(2)]
    except Exception: return []
if __name__ == "__main__":
    with multiprocessing.Pool(8) as p:
        for rs in p.imap_unordered(one, glob.glob(saved[1] + "/*.SC2Replay"), 8):
            for r in rs: print(json.dumps(r), flush=True)
