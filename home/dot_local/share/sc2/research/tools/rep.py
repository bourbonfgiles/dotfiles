import sys, mpyq, collections
from s2protocol import versions
arc = mpyq.MPQArchive(sys.argv[1])
h = versions.latest().decode_replay_header(arc.header['user_data_header']['content'])
p = versions.build(h['m_version']['m_baseBuild'])
d = p.decode_replay_details(arc.read_file('replay.details'))
t = lambda loop: f"{int(loop/22.4)//60}:{int(loop/22.4)%60:02d}"
s = lambda b: b.decode() if isinstance(b, bytes) else b
print("map", s(d['m_title']), "length", t(h['m_elapsedGameLoops']))
for i, pl in enumerate(d['m_playerList']):
    print("player", i+1, s(pl['m_name']), s(pl['m_race']), {1:"win",2:"loss"}.get(pl['m_result'], pl['m_result']))
units = {}; out = collections.defaultdict(list); stats = collections.defaultdict(list)
for e in p.decode_replay_tracker_events(arc.read_file('replay.tracker.events')):
    n = s(e['_event']).split('.')[-1]; loop = e['_gameloop']
    if n == 'SPlayerStatsEvent':
        st = e['m_stats']; stats[e['m_playerId']].append((loop, st['m_scoreValueWorkersActiveCount'], st['m_scoreValueFoodUsed']//4096, st['m_scoreValueFoodMade']//4096, st['m_scoreValueMineralsCurrent'], st['m_scoreValueVespeneCurrent'], st['m_scoreValueMineralsCollectionRate'], st['m_scoreValueVespeneCollectionRate'], st['m_scoreValueMineralsLostArmy']+st['m_scoreValueVespeneLostArmy'], st['m_scoreValueMineralsKilledArmy']+st['m_scoreValueVespeneKilledArmy']))
    elif n in ('SUnitBornEvent', 'SUnitInitEvent'):
        u = s(e['m_unitTypeName']); pid = e['m_controlPlayerId']
        units[(e['m_unitTagIndex'], e['m_unitTagRecycle'])] = (pid, u)
        if pid and loop > 0 and not u.startswith(('Larva','Broodling','Locust','Interceptor','Changeling','Egg','CreepTumor','AdeptPhaseShift','Disruptor Phased','InvisibleTarget','MULE')):
            out[pid].append((loop, u + ("*" if n == 'SUnitInitEvent' else "")))
    elif n == 'SUnitTypeChangeEvent':
        k = (e['m_unitTagIndex'], e['m_unitTagRecycle'])
        if k in units and loop > 0:
            u = s(e['m_unitTypeName']); pid = units[k][0]
            if u in ('Lair','Hive','GreaterSpire','Overseer','Ravager','Lurker','LurkerMP','BroodLord','Baneling','Archon','WarpGate','OrbitalCommand','PlanetaryFortress') : out[pid].append((loop, u))
    elif n == 'SUpgradeEvent' and loop > 0:
        out[e['m_playerId']].append((loop, "UP " + s(e['m_upgradeTypeName'])))
for pid in sorted(out):
    print(f"\n== player {pid} stats (time workers supply/cap min gas minrate gasrate lostArmy killedArmy)")
    for r in stats[pid]:
        if int(r[0]/22.4) % 30 < 8: print(t(r[0]), *r[1:])
    print(f"== player {pid} timeline (* = started)")
    # compress consecutive same units
    last = None; cnt = 0; tl = sorted(out[pid])
    rows = []
    for loop, u in tl:
        rows.append(f"{t(loop)} {u}")
    print("\n".join(rows))
