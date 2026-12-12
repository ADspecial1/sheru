"""GDScript -> graphify graph.json (graphify has no .gd parser).
Nodes: one per script, one per func. Edges: contains, uses (class_name /
autoload / preload const), calls (Name.func( across scripts).
Usage: python3 tools/gd_graph.py && graphify merge-graphs graphify-out/graph.json graphify-out/gd-graph.json
"""
import json, re, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
files = sorted((ROOT / "scripts").glob("*.gd"))
fid = lambda p: "gd_" + p.stem
autoload = {m[0]: m[1] for m in re.findall(r'^(\w+)="\*res://scripts/(\w+)\.gd"', (ROOT / "project.godot").read_text(), re.M)}
cls = {}
for p in files:
    m = re.search(r"^class_name (\w+)", p.read_text(), re.M)
    if m:
        cls[m[1]] = p.stem
names = {**autoload, **cls}  # global name -> script stem

nodes, links = [], []
def edge(s, t, rel, f, line):
    links.append({"source": s, "target": t, "relation": rel, "confidence": "EXTRACTED", "confidence_score": 1.0,
                  "weight": 1.0, "source_file": f, "source_location": f"L{line}", "_origin": "ast"})

stems = {p.stem for p in files}
for p in files:
    rel = str(p.relative_to(ROOT)); src = p.read_text().splitlines()
    nodes.append({"id": fid(p), "label": p.name, "file_type": "code", "source_file": rel, "source_location": "L1", "_origin": "ast"})
    local = dict(names)  # const X = preload("res://scripts/y.gd")
    for i, l in enumerate(src, 1):
        m = re.match(r"\s*(?:static\s+)?func\s+(\w+)", l)
        if m:
            n = f"{fid(p)}_{m[1]}"
            nodes.append({"id": n, "label": f"{m[1]}()", "_callable": True, "file_type": "code", "source_file": rel, "source_location": f"L{i}", "_origin": "ast"})
            edge(fid(p), n, "contains", rel, i)
        for c, s in re.findall(r'(?:const|var)\s+(\w+)\s*(?::\s*\w+\s*)?=\s*(?:pre)?load\("res://scripts/(\w+)\.gd"\)', l):
            local[c] = s
    seen = set()
    for i, l in enumerate(src, 1):
        for name, fn in re.findall(r"\b([A-Z]\w*)\.(\w+)\s*\(", l):
            s = local.get(name)
            if s and s != p.stem and s in stems:
                if (s, None) not in seen:
                    seen.add((s, None)); edge(fid(p), "gd_" + s, "uses", rel, i)
                if (s, fn) not in seen and re.search(rf"^\s*(static\s+)?func\s+{fn}\b", (ROOT / "scripts" / f"{s}.gd").read_text(), re.M):
                    seen.add((s, fn)); edge(fid(p), f"gd_{s}_{fn}", "calls", rel, i)
        for s in re.findall(r'load\("res://scripts/(\w+)\.gd"\)', l):
            if s in stems and (s, None) not in seen:
                seen.add((s, None)); edge(fid(p), "gd_" + s, "uses", rel, i)

out = ROOT / "graphify-out" / "gd-graph.json"
out.write_text(json.dumps({"directed": True, "multigraph": False, "graph": {"schema_version": 1}, "nodes": nodes, "links": links, "hyperedges": []}))
ids = {n["id"] for n in nodes}
bad = [e for e in links if e["target"] not in ids]
assert not bad, bad[:3]  # every edge lands on a real node
print(f"{len(files)} scripts, {len(nodes)} nodes, {len(links)} edges -> {out}", file=sys.stderr)
