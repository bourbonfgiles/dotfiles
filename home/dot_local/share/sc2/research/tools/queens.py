import sys, json, os, re, glob, multiprocessing
sys.path.insert(0, os.path.dirname(__file__))
import pro  # imp shim, mpyq, versions, txt, T
from pro import mpyq, versions, txt, T
def one(path):
    try:
        arc = mpyq.MPQArchive(path)
        head = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
        v = head["m_version"]; ver = f"{v['m_major']}.{v['m_minor']}.{v['m_revision']}"
        if ver == "5.0.16": return []
        have = sorted(int(m) for m in re.findall(r"protocol(\d+)\.py", " ".join(os.listdir(os.path.dirname(versions.__file__)))))
        b = v["m_baseBuild"]; proto = versions.build(b if b in have else max([h for h in have if h <= b] or have))
        pl = [(txt(p["m_name"]), txt(p["m_race"])) for p in proto.decode_replay_details(arc.read_file("replay.details"))["m_playerList"]]
        if len(pl) != 2: return []
        q = {1: [], 2: []}
        for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
            if txt(e["_event"]).endswith("SUnitBornEvent") and txt(e["m_unitTypeName"]) == "Queen" and e["m_controlPlayerId"] in q:
                q[e["m_controlPlayerId"]].append(T(e["_gameloop"]))
        return [{"opp": pl[1 - i][1], "queens": sorted(q[i + 1])} for i in range(2) if pl[i][1] == "Zerg"]
    except Exception: return []
if __name__ == "__main__":
    files = glob.glob(sys.argv[1] + "/*.SC2Replay")
    with multiprocessing.Pool(8) as p:
        for rs in p.imap_unordered(one, files, 8):
            for r in rs: print(json.dumps(r), flush=True)
