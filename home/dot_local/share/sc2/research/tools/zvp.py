import sys, json, importlib.util, types, os, re
imp = types.ModuleType("imp")
def find_module(name, path): return None, f"{path[0]}/{name}.py", None
def load_module(name, fp, path, desc):
    spec = importlib.util.spec_from_file_location(name, path); mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod; spec.loader.exec_module(mod); return mod
imp.find_module, imp.load_module = find_module, load_module
sys.modules.setdefault("imp", imp)
import mpyq
from s2protocol import versions
have = sorted(int(m) for m in re.findall(r"protocol(\d+)\.py", " ".join(os.listdir(os.path.dirname(versions.__file__)))))
txt = lambda b: b.decode(errors="replace") if isinstance(b, bytes) else b
for path in sys.argv[1:]:
    try:
        arc = mpyq.MPQArchive(path)
        head = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
        v = head["m_version"]; b = v["m_baseBuild"]
        if v["m_revision"] == 16: continue
        proto = versions.build(b if b in have else max([h for h in have if h <= b] or have))
        det = proto.decode_replay_details(arc.read_file("replay.details"))
        pl = [(txt(p["m_race"]), p["m_result"]) for p in det["m_playerList"]]
        if len(pl) != 2 or sorted(r for r, _ in pl) != ["Protoss", "Zerg"]: continue
        z = 1 + [r for r, _ in pl].index("Zerg"); p = 3 - z
        ev = {"ms": None, "batt": 0, "cannon": 0, "zwin": pl[z - 1][1] == 1, "len": head["m_elapsedGameLoops"] / 22.4,
              "zunits": {}, "abduct": 0, "nexus_killed_by8": 0, "nexus_killed_by12": 0}
        tags = {}
        for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
            k = txt(e["_event"]).split(".")[-1]; t = e["_gameloop"] / 22.4
            if k in ("SUnitBornEvent", "SUnitInitEvent"):
                n = txt(e["m_unitTypeName"]); pid = e["m_controlPlayerId"]
                tags[(e["m_unitTagIndex"], e["m_unitTagRecycle"])] = (pid, n)
                if pid == p and n == "Mothership" and ev["ms"] is None: ev["ms"] = t
                if pid == p and n == "ShieldBattery" and t < 600: ev["batt"] += 1
                if pid == p and n == "PhotonCannon" and t < 600: ev["cannon"] += 1
                if pid == z and t < 720: ev["zunits"][n] = ev["zunits"].get(n, 0) + 1
            elif k == "SUnitDiedEvent":
                pid, n = tags.get((e["m_unitTagIndex"], e["m_unitTagRecycle"]), (None, None))
                if pid == p and n == "Nexus":
                    if t < 480: ev["nexus_killed_by8"] += 1
                    if t < 720: ev["nexus_killed_by12"] += 1
        print(json.dumps(ev))
    except Exception as ex:
        pass
