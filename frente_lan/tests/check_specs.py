#!/usr/bin/env python3
"""Trazabilidad: todo requisito [auto] tiene un test que lo cita, y ningún test cita uno inexistente."""
import glob, os, re, sys
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
reqs = {}
for f in glob.glob("specs/*.md"):
    for r, k in re.findall(r"^- (REQ-\d{3}-\d+) \[(\w+)\]", open(f).read(), re.M):
        if r in reqs: sys.exit(f"repetido: {r}")
        reqs[r] = k
cited = set()
for f in glob.glob("tests/*"):
    if f.endswith("check_specs.py") or not os.path.isfile(f): continue
    for base, tail in re.findall(r"REQ-(\d{3})-(\d+(?:/\d+)*)", open(f).read()):
        cited |= {f"REQ-{base}-{n}" for n in tail.split("/")}
bad = [f"sin test: {r}" for r, k in reqs.items() if k == "auto" and r not in cited]
bad += [f"no existe en specs: {r}" for r in cited if r not in reqs]
print("\n".join(bad) or f"specs: {len(reqs)} requisitos, {sum(k == 'auto' for k in reqs.values())} automáticos, todos con test")
sys.exit(bool(bad))
