"""Your replays with their dates, one JSON line per player: dated.py <replay dir>... > me.jsonl"""
import sys, os, json, glob, multiprocessing, datetime
ARGS = list(__import__("sys").argv[1:])
sys.path.insert(0, os.path.expanduser("~/.local/share/sc2/research/tools"))
import full
from full import mpyq, versions
def go(path):
    rs = full.one(path)
    try:
        arc = mpyq.MPQArchive(path)
        head = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
        b = head["m_version"]["m_baseBuild"]
        import re
        have = sorted(int(m) for m in re.findall(r"protocol(\d+)\.py", " ".join(os.listdir(os.path.dirname(versions.__file__)))))
        proto = versions.build(b if b in have else max([h for h in have if h <= b] or have))
        det = proto.decode_replay_details(arc.read_file("replay.details"))
        ts = (det["m_timeUTC"] - 116444736000000000) / 1e7
        d = datetime.datetime.utcfromtimestamp(ts).isoformat()
    except Exception: d = None
    for r in rs: r["date"] = d; r["path"] = path
    return rs
if __name__ == "__main__":
    files = []
    for d in ARGS: files += glob.glob(d + "/*.SC2Replay")
    with multiprocessing.Pool(8) as p:
        for rs in p.imap_unordered(go, files, 4):
            for r in rs: print(json.dumps(r), flush=True)
