import json, sys, statistics as st, collections
pro, race = sys.argv[1], sys.argv[2]
g = [json.loads(l) for l in open(sys.argv[3]) if '"error"' not in l]
g = [x for x in g if x["pro"] == pro and x["opprace"] == race and x["ver"] != "5.0.16" and x["length"] > 300]
med = lambda v: (st.median(v) if v else None)
mm = lambda s: None if s is None else f"{int(s)//60}:{int(s)%60:02d}"
print(f"{pro} v {race}: {len(g)} games, won {sum(x['win'] for x in g)}")
print("drones by minute (median, games still going):", {m: med([x["me_workers"][str(m)] for x in g if x["length"] >= m*60]) for m in range(2, 13)})
print("opp workers:", {m: med([x["op_workers"][str(m)] for x in g if x["length"] >= m*60]) for m in range(3, 11)})
print("supply:", {m: med([x["me_supply"][str(m)] for x in g if x["length"] >= m*60]) for m in range(4, 13)})
for k in range(4): print(f"hatch {k+1}:", mm(med([x["me_hatch"][k] for x in g if x["me_hatch"][k]])))
keys = ["SpawningPool","Extractor","Queen","RoachWarren","BanelingNest","Lair","EvolutionChamber","HydraliskDen","Spire","InfestationPit","Hive","LurkerDenMP","UltraliskCavern","SporeCrawler","SpineCrawler","Overseer","Roach","Ravager","Hydralisk","Baneling","Mutalisk","LurkerMP","Corruptor","Viper","Infestor","SwarmHostMP","Ultralisk","BroodLord"]
for k in keys:
    v = [x["me_first"][k] for x in g if k in x["me_first"]]
    if v: print(f"  first {k:16} in {len(v):2}/{len(g)} games, median {mm(med(v))}")
print("evo 1/2:", mm(med([x["me_evos"][0] for x in g if x["me_evos"][0]])), mm(med([x["me_evos"][1] for x in g if x["me_evos"][1]])))
print("queens by 3/4/5/6 min:", {m: med([x["me_queens_by"][str(m)] for x in g]) for m in (3,4,5,6)})
print("spores by 5/7/9:", {m: med([x["me_spores_by"][str(m)] for x in g]) for m in (5,7,9)})
ups = collections.defaultdict(list)
for x in g:
    seen=set()
    for t,n in x["me_ups"]:
        if n not in seen: ups[n].append(t); seen.add(n)
for n,v in sorted(ups.items(), key=lambda kv: med(kv[1])):
    if len(v) >= len(g)//3: print(f"  upgrade {n:30} {len(v):2} games, done {mm(med(v))}")
print("opp 3rd base:", mm(med([x["op_bases"][2] for x in g if x["op_bases"][2]])))
print("first fight (min):", med([x["first_fight_min"] for x in g if x["first_fight_min"]]))
