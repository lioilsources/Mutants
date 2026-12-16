#!/usr/bin/env python3
"""Check a figure GLB against the contract in PLAN-KOLEKCE §6.1.

Usage: validate_glb.py <figure.glb> [...]. Exits 1 if any file fails.
Needs: trimesh, numpy.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
import trimesh

MAX_TRIS = 25_000
MAX_BYTES = 2_000_000
MAX_TEXTURE = 1024
LIMBS = {"Head", "Front.L", "Front.R", "Back.L", "Back.R", "Tail", "Extra", "Extra.L", "Extra.R"}
REQUIRED = {"Head"}


def gltf_json(data):
    n = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20 : 20 + n])


def check(path):
    errors = []
    data = Path(path).read_bytes()
    doc = gltf_json(data)
    if len(data) > MAX_BYTES:
        errors.append(f"size {len(data)} B > {MAX_BYTES}")
    if len(doc.get("materials", [])) != 1:
        errors.append(f"{len(doc.get('materials', []))} materials, want 1")
    if doc.get("skins"):
        errors.append("skinning is not allowed")

    nodes = doc["nodes"]
    by_name = {n.get("name"): i for i, n in enumerate(nodes)}
    children = lambda name: {nodes[c].get("name") for c in nodes[by_name[name]].get("children", [])}
    if "Root" not in by_name or "Torso" not in children("Root"):
        errors.append("missing Root > Torso")
    else:
        limbs = children("Torso")
        if not REQUIRED <= limbs:
            errors.append(f"Torso lacks {sorted(REQUIRED - limbs)}")
        if limbs - LIMBS:
            errors.append(f"unknown nodes under Torso: {sorted(limbs - LIMBS)}")

    scene = trimesh.load(path)
    tris = sum(len(g.faces) for g in scene.geometry.values())
    if tris > MAX_TRIS:
        errors.append(f"{tris} triangles > {MAX_TRIS}")
    lo, hi = scene.bounds
    if abs(hi[1] - lo[1] - 1.0) > 0.01 or abs(lo[1]) > 0.01:
        errors.append(f"y spans {lo[1]:.3f}..{hi[1]:.3f}, want 0..1")
    for g in scene.geometry.values():
        tex = getattr(g.visual.material, "baseColorTexture", None)
        if tex is not None and max(tex.size) > MAX_TEXTURE:
            errors.append(f"texture {tex.size} > {MAX_TEXTURE}")
            break

    status = "OK" if not errors else "FAIL"
    print(f"{status} {path}: {tris} tris, {len(data) / 1e6:.2f} MB")
    for e in errors:
        print(f"  - {e}")
    return not errors


if __name__ == "__main__":
    results = [check(p) for p in sys.argv[1:]]
    sys.exit(0 if results and all(results) else 1)
