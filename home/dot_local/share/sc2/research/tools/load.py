import json, statistics as st
RACE={"저그":"Zerg","테란":"Terran","프로토스":"Protoss","Зерги":"Zerg","Терраны":"Terran","Протоссы":"Protoss","星灵":"Protoss","人类":"Terran","异虫":"Zerg","Terrano":"Terran","Zergi":"Zerg","Protosi":"Protoss"}
def load(p):
    out=[]
    for l in open(p):
        r=json.loads(l)
        if "error" in r: continue
        r["race"]=RACE.get(r["race"],r["race"]); r["opp"]=RACE.get(r["opp"],r["opp"]); out.append(r)
    return out
f=lambda s: f"{int(s)//60}:{int(s)%60:02d}"
def nth(r,name,k,kinds="BI"):
    ts=sorted(t for t,n,kd in r["ev"] if n==name and kd in kinds)
    return ts[k-1] if len(ts)>=k else None
def count(r,name,by):
    return sum(1 for t,n,kd in r["ev"] if n==name and t<=by and kd in "BIM")
def med(v): return st.median(v) if v else None
