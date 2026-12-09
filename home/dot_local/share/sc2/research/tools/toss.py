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
        if sorted(pl) != ["Protoss", "Zerg"]: return []
        pp = pl.index("Protoss") + 1
        out = {"ups": {}, "adepts": [], "twilight": None, "stalkers": [], "zealots": []}
        for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
            k = txt(e["_event"]).split(".")[-1]; t = T(e["_gameloop"])
            if t > 600: break
            if k == "SUpgradeEvent" and e["m_playerId"] == pp:
                out["ups"].setdefault(txt(e["m_upgradeTypeName"]), round(t))
            elif k in ("SUnitBornEvent", "SUnitInitEvent") and e["m_controlPlayerId"] == pp:
                n = txt(e["m_unitTypeName"])
                if n == "Adept": out["adepts"].append(round(t))
                elif n == "Stalker": out["stalkers"].append(round(t))
                elif n == "Zealot": out["zealots"].append(round(t))
                elif n == "TwilightCouncil" and out["twilight"] is None: out["twilight"] = round(t)
        return [out]
    except Exception: return []
if __name__ == "__main__":
    with multiprocessing.Pool(8) as p:
        for rs in p.imap_unordered(one, glob.glob(saved[1] + "/*.SC2Replay"), 8):
            for r in rs: print(json.dumps(r), flush=True)
