#!/usr/bin/env python3
"""Reduce the triangle count of a SAMPart3D parts GLB, keeping UVs and nodes.

Each part_NN mesh is decimated with MeshLab's texture-aware quadric edge
collapse by the same ratio, so the figure fits the triangle budget. Node
names and transforms are kept, so build_figure.py can use the output as a
drop-in source.

Needs pymeshlab (GPL, offline tool only), which has no wheels for every
Python: run it from a separate venv with pymeshlab, trimesh and pillow.

Usage: decimate_parts.py <parts.glb> <out.glb> [--max-tris 24000]
"""
import argparse
import os
import tempfile

import numpy as np
import pymeshlab
import trimesh


def decimate(mesh: trimesh.Trimesh, target: int, tmp: str) -> trimesh.Trimesh:
    if len(mesh.faces) <= target:
        return mesh
    src = os.path.join(tmp, "in.obj")
    dst = os.path.join(tmp, "out.obj")
    mesh.export(src)
    ms = pymeshlab.MeshSet()
    ms.load_new_mesh(src)
    ms.meshing_decimation_quadric_edge_collapse_with_texture(
        targetfacenum=target, preserveboundary=True, planarquadric=True)
    ms.save_current_mesh(dst, save_textures=False)
    out = trimesh.load(dst, process=False, force="mesh")
    # Keep the original material (texture) and drop the OBJ round-trip one.
    out.visual = trimesh.visual.TextureVisuals(
        uv=out.visual.uv, material=mesh.visual.material)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out")
    ap.add_argument("--max-tris", type=int, default=24000)
    a = ap.parse_args()

    scene = trimesh.load(a.src)
    total = sum(len(g.faces) for g in scene.geometry.values())
    ratio = min(1.0, a.max_tris / total)
    with tempfile.TemporaryDirectory() as tmp:
        for name, g in list(scene.geometry.items()):
            target = max(16, int(len(g.faces) * ratio))
            scene.geometry[name] = decimate(g, target, tmp)
    after = sum(len(g.faces) for g in scene.geometry.values())
    scene.export(a.out)
    print(f"{total} -> {after} triangles ({np.round(ratio, 3)})")


if __name__ == "__main__":
    main()
