# Convert @workers to @supply for steps at/after 2:00: add the median pro (supply - workers) at that time.
import json, ast, re, sys, statistics as st
from collections import defaultdict
diff = defaultdict(lambda: defaultdict(list))
for l in open(sys.argv[1]):
    r = json.loads(l)
    s = r['stats'] if isinstance(r['stats'], dict) else ast.literal_eval(r['stats'])
    for m, (w, f) in s.items(): diff[(r['race'][0], r['opp'][0])][int(m)].append(f - w)
med = {k: {m: st.median(v[m]) for m in v if len(v[m]) > 20} for k, v in diff.items()}
def at(k, t):
    m = int(t // 60); a, b = med[k].get(m), med[k].get(m + 1, med[k].get(m))
    return a + (b - a) * (t / 60 - m)
for path in sys.argv[2:]:
    name = path.split('/')[-1][:3].upper(); k = (name[0], name[2])
    out = []
    for line in open(path):
        mm = re.match(r'(do|if) (\d+):(\d\d) @(\d+) (.*)', line)
        if mm and int(mm[2]) * 60 + int(mm[3]) >= 120:
            t = int(mm[2]) * 60 + int(mm[3]); n = int(mm[4]) + round(at(k, t))
            line = f"{mm[1]} {mm[2]}:{mm[3]} @{n} {mm[5]}\n"
        out.append(line)
    open(path, 'w').write(''.join(out))
