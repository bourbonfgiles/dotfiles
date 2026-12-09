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
        pl = [txt(p["m_race"]) for p in proto.decode_replay_details(arc.read_file("replay.details"))["m_playerList"]]
        if len(pl) != 2: return []
        h = {1: [], 2: []}; gas = {1: [], 2: []}
        for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
            k = txt(e["_event"]).split(".")[-1]; t = T(e["_gameloop"])
            if t > 720: break
            if k in ("SUnitBornEvent", "SUnitInitEvent") and e["m_controlPlayerId"] in h:
                n = txt(e["m_unitTypeName"])
                if n == "Hatchery": h[e["m_controlPlayerId"]].append((round(t), e["m_x"], e["m_y"]))
                elif n == "Extractor": gas[e["m_controlPlayerId"]].append((round(t), e["m_x"], e["m_y"]))
        return [{"opp": pl[1 - i], "hatch": h[i + 1], "gas": gas[i + 1]} for i in range(2) if pl[i] == "Zerg"]
    except Exception: return []
if __name__ == "__main__":
    with multiprocessing.Pool(8) as p:
        for rs in p.imap_unordered(one, glob.glob(saved[1] + "/*.SC2Replay"), 8):
            for r in rs: print(json.dumps(r), flush=True)
