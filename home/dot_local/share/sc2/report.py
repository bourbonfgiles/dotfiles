"""Grade a StarCraft II replay against the panel's pro targets, as JSON.

python3 report.py <file.SC2Replay> <your name> '<targets JSON>'
Targets are the matchup file's macro lines, as the panel parsed them:
[{"t": 300, "drones": 52, "army": 25, "queens": 6, "bases": 3}, ...].
Each row: what was due, what you had, and a grade (good from 90 %, close
from 75 %, else low). Plus supply blocks and money banked, 3:00 to 8:00.
Needs Blizzard's s2protocol (the venv from run_onchange_after_75-sc2).
"""
import importlib.util, json, sys, types

# s2protocol still imports imp, which Python 3.12 removed.
imp = types.ModuleType("imp")
def find_module(name, path): return None, f"{path[0]}/{name}.py", None
def load_module(name, fp, path, desc):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec); sys.modules[name] = mod
    spec.loader.exec_module(mod); return mod
imp.find_module, imp.load_module = find_module, load_module
sys.modules.setdefault("imp", imp)

import os, re
import mpyq
from s2protocol import versions

path, me, targets = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])
arc = mpyq.MPQArchive(path)
head = versions.latest().decode_replay_header(arc.header["user_data_header"]["content"])
# A new game build often has no protocol yet: the nearest older one reads it.
have = sorted(int(b) for b in re.findall(r"protocol(\d+)\.py", " ".join(os.listdir(os.path.dirname(versions.__file__)))))
build = head["m_version"]["m_baseBuild"]
proto = versions.build(build if build in have else max([b for b in have if b <= build] or have))
text = lambda b: b.decode(errors="replace") if isinstance(b, bytes) else b
details = proto.decode_replay_details(arc.read_file("replay.details"))
players = [(text(p["m_name"]), text(p["m_race"]), p["m_result"]) for p in details["m_playerList"]]
# You: your name, else the only Zerg or Protoss player, else player 1.
names = [re.sub(r"^&lt;.*?&gt;<sp/>|^<.*?>\s*", "", n) for n, _, _ in players]
mine = next((i for i, n in enumerate(names) if me and n == me), None)
if mine is None:
    zp = [i for i, (_, r, _) in enumerate(players) if r in ("Zerg", "Protoss")]
    mine = zp[0] if len(zp) == 1 else 0
pid = mine + 1

stats, bases, queens = [], [], []
for e in proto.decode_replay_tracker_events(arc.read_file("replay.tracker.events")):
    kind, t = text(e["_event"]).split(".")[-1], e["_gameloop"] / 22.4
    if kind == "SPlayerStatsEvent" and e["m_playerId"] == pid:
        s = e["m_stats"]; g = lambda k: s["m_scoreValue" + k]
        stats.append({"t": t, "workers": g("WorkersActiveCount"), "used": g("FoodUsed") // 4096,
                      "made": g("FoodMade") // 4096, "bank": g("MineralsCurrent") + g("VespeneCurrent")})
    elif kind in ("SUnitBornEvent", "SUnitInitEvent") and e["m_controlPlayerId"] == pid and t > 0:
        n = text(e["m_unitTypeName"])
        if n in ("Hatchery", "Nexus", "CommandCenter"): bases.append(t)
        elif n == "Queen" and kind == "SUnitBornEvent": queens.append(t)

def at(sec):
    r = [s for s in stats if s["t"] <= sec + 5]
    return r[-1] if r else None
def grade(have, want):
    if want is None or have is None: return "none"
    return "good" if have >= 0.9 * want else "close" if have >= 0.75 * want else "low"

length = head["m_elapsedGameLoops"] / 22.4
rows = []
for tg in targets:
    t = tg["t"]
    if t < 180 or t > 480 or t > length: continue
    s = at(t)
    if not s: continue
    m = f"{int(t) // 60}:{int(t) % 60:02d}"
    for key, have in (("drones", s["workers"]), ("army", s["used"] - s["workers"]),
                      ("queens", sum(q <= t for q in queens)), ("bases", 1 + sum(b <= t for b in bases))):
        if tg.get(key) is not None:
            rows.append({"time": m, "what": key, "want": tg[key], "have": have, "grade": grade(have, tg[key])})

# Supply blocked: stats every 10 s, counted when used has reached made (below 200).
window = [s for s in stats if 180 <= s["t"] <= 480]
blocked = 10 * sum(1 for s in window if s["made"] < 200 and s["used"] >= s["made"])
bank = round(sum(s["bank"] for s in window) / len(window)) if window else 0
print(json.dumps({
    "you": names[mine], "race": players[mine][1],
    "them": next((f"{names[i]} ({r})" for i, (_, r, _) in enumerate(players) if i != mine), ""),
    "result": {1: "Victory", 2: "Defeat"}.get(players[mine][2], "Tie"),
    "length": f"{int(length) // 60}:{int(length) % 60:02d}",
    "rows": rows,
    "blocked": {"have": blocked, "grade": "good" if blocked <= 10 else "close" if blocked <= 30 else "low"},
    "bank": {"have": bank, "grade": "good" if bank <= 600 else "close" if bank <= 1000 else "low"},
}))
