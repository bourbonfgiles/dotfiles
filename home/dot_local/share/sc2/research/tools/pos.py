import sys, importlib.util, types
exec(open(sys.argv[2]).read().split("import mpyq")[0])
import mpyq
from s2protocol import versions
arc = mpyq.MPQArchive(sys.argv[1])
h = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
p = versions.build(h["m_version"]["m_baseBuild"])
t = lambda l: f"{int(l/22.4)//60}:{int(l/22.4)%60:02d}"
tags = {}
for e in p.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
    k = e["_event"].split(".")[-1]
    if k in ("SUnitBornEvent","SUnitInitEvent"):
        n = e["m_unitTypeName"].decode()
        tags[(e["m_unitTagIndex"],e["m_unitTagRecycle"])] = n
        if n in ("PhotonCannon","Pylon","Hatchery","ShieldBattery","Nexus") or (e["_gameloop"]==0 and n in ("Hatchery","Nexus")):
            print(t(e["_gameloop"]), e["m_controlPlayerId"], n, e["m_x"], e["m_y"])
    elif k == "SUnitDiedEvent":
        n = tags.get((e["m_unitTagIndex"],e["m_unitTagRecycle"]))
        if n in ("PhotonCannon","Pylon","Hatchery","Drone","ShieldBattery") and e["_gameloop"] < 22.4*480:
            print(t(e["_gameloop"]), "DIED", n, e.get("m_x"), e.get("m_y"), "killer", e.get("m_killerPlayerId"))
