import sys, json, os, re, glob, multiprocessing
sys.argv_saved = list(sys.argv); sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.dirname(__file__))
import io, contextlib
with contextlib.redirect_stdout(io.StringIO()):
    import pro
from pro import mpyq, versions, txt, T
UNITS = ("Extractor", "Hatchery", "EvolutionChamber", "Zergling", "Roach", "Baneling", "Ravager", "Hydralisk", "Mutalisk", "Queen", "SpineCrawler", "SporeCrawler")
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
        u = {1: {}, 2: {}}; tags = {}
        for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
            k = txt(e["_event"]).split(".")[-1]; t = T(e["_gameloop"])
            if t > 540: break
            if k in ("SUnitBornEvent", "SUnitInitEvent"):
                n = txt(e["m_unitTypeName"]); pid = e["m_controlPlayerId"]
                tags[(e["m_unitTagIndex"], e["m_unitTagRecycle"])] = pid
                if pid in u and n in UNITS: u[pid].setdefault(n, []).append(round(t))
            elif k == "SUnitTypeChangeEvent":
                n = txt(e["m_unitTypeName"]); pid = tags.get((e["m_unitTagIndex"], e["m_unitTagRecycle"]))
                if pid in u and n in ("Baneling", "Ravager"): u[pid].setdefault(n, []).append(round(t))
        return [{"opp": pl[1 - i], "units": u[i + 1]} for i in range(2) if pl[i] == "Zerg"]
    except Exception: return []
if __name__ == "__main__":
    with multiprocessing.Pool(8) as p:
        for rs in p.imap_unordered(one, glob.glob(sys.argv_saved[1] + "/*.SC2Replay"), 8):
            for r in rs: print(json.dumps(r), flush=True)
