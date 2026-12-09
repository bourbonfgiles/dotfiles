"""Pick the best match per icon from the extracted DDS files and save PNGs."""
import sys, pathlib
from PIL import Image
raw, out, names = map(pathlib.Path, sys.argv[1:4])
out.mkdir(parents=True, exist_ok=True)
files = sorted(raw.iterdir())
missing = []
for line in names.read_text().split("\n"):
    if not line.strip(): continue
    name, stem = line.split()
    hits = [f for f in files if f.name.lower().endswith("_" + stem + ".dds")]
    if not hits: missing.append(name); continue
    # Prefer the newest campaign's base copy (void, then swarm, then liberty).
    rank = lambda f: (0 if "void" in f.name.lower() else 1 if "swarm" in f.name.lower() else 2, len(f.name))
    Image.open(sorted(hits, key=rank)[0]).convert("RGBA").resize((96, 96), Image.LANCZOS).save(out / f"{name}.png")
print(f"{len(list(out.glob('*.png')))} icons in {out}", "| missing:", " ".join(missing) or "none")
