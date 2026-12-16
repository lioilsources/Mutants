#!/usr/bin/env python3
"""Build a jointed figure GLB (PLAN-KOLEKCE §6.1) from a part-segmented mesh.

Input: a GLB whose parts are separate nodes (part_NN, e.g. from SAMPart3D)
and a slot mapping from Prompts/3d/rig.json. Output: a GLB with the node tree
Root > Torso > {Head, Front.L, Front.R, Back.L, Back.R, Tail, Extra.L, Extra.R},
each node's origin at its joint, +Y up, facing +Z, feet on y = 0, height 1.0.

Moves are not baked here: they are rotations about the joints, played by the
app (lib/ui/figure/figure_moves.dart), so one set works for every figure.

Usage: build_figure.py <figure_id> <parts_dir> <out.glb> [--rig rig.json]
Needs: trimesh, numpy, scipy.
"""
import argparse
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
import trimesh
from scipy.spatial import cKDTree

PAIRED = {"front": "Front", "back": "Back", "extra": "Extra"}
SINGLE = {"head": "Head", "tail": "Tail"}
# Vertices of a part closer than this to the torso (in normalized units)
# form the seam whose centre becomes the joint.
SEAM = 0.012
# Base colour has no alpha, so JPEG keeps the file inside the 2 MB budget.
JPEG_QUALITY = 90

FRONT_TO_Z = {
    "+Z": 0.0,
    "-Z": np.pi,
    "+X": -np.pi / 2,
    "-X": np.pi / 2,
}


def merge(meshes):
    """Concatenate textured meshes that share one material, keeping UVs."""
    verts, faces, uvs, offset = [], [], [], 0
    for m in meshes:
        verts.append(m.vertices)
        faces.append(m.faces + offset)
        uvs.append(m.visual.uv)
        offset += len(m.vertices)
    material = meshes[0].visual.material
    return trimesh.Trimesh(
        vertices=np.vstack(verts),
        faces=np.vstack(faces),
        visual=trimesh.visual.TextureVisuals(uv=np.vstack(uvs), material=material),
        process=False,
    )


def seam_centre(part, torso_tree):
    d, _ = torso_tree.query(part.vertices)
    near = part.vertices[d < SEAM]
    if len(near) < 8:
        # No real contact: take the part's vertices nearest to the torso.
        near = part.vertices[np.argsort(d)[: max(8, len(d) // 20)]]
    return near.mean(axis=0)


def jpeg_textures(glb):
    """Re-encode PNG images in a GLB as JPEG and repack the binary chunk."""
    from PIL import Image

    json_len = struct.unpack("<I", glb[12:16])[0]
    doc = json.loads(glb[20 : 20 + json_len])
    bin_start = 20 + json_len + 8
    blob = glb[bin_start : bin_start + struct.unpack("<I", glb[20 + json_len : 24 + json_len])[0]]
    views = doc["bufferViews"]
    chunks = [bytes(blob[v.get("byteOffset", 0) : v.get("byteOffset", 0) + v["byteLength"]]) for v in views]
    for img in doc.get("images", []):
        if img.get("mimeType") != "image/png":
            continue
        out = io.BytesIO()
        Image.open(io.BytesIO(chunks[img["bufferView"]])).convert("RGB").save(
            out, "JPEG", quality=JPEG_QUALITY
        )
        chunks[img["bufferView"]] = out.getvalue()
        img["mimeType"] = "image/jpeg"
    data = bytearray()
    for v, c in zip(views, chunks):
        data += b"\0" * (-len(data) % 4)
        v["byteOffset"] = len(data)
        v["byteLength"] = len(c)
        data += c
    data += b"\0" * (-len(data) % 4)
    doc["buffers"] = [{"byteLength": len(data)}]
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    total = 12 + 8 + len(js) + 8 + len(data)
    return (
        struct.pack("<4sII", b"glTF", 2, total)
        + struct.pack("<I4s", len(js), b"JSON") + js
        + struct.pack("<I4s", len(data), b"BIN\0") + bytes(data)
    )


def build(figure_id, parts_dir, out_path, rig_path):
    rig = json.loads(Path(rig_path).read_text())[figure_id]
    src = trimesh.load(Path(parts_dir) / rig["source"])
    parts = {}
    for name in src.graph.nodes_geometry:
        transform, geom = src.graph[name]
        mesh = src.geometry[geom].copy()
        mesh.apply_transform(transform)
        parts[int(name.split("_")[-1])] = mesh

    used = [p for ids in rig["slots"].values() for p in ids]
    missing = sorted(set(parts) - set(used))
    unknown = sorted(set(used) - set(parts))
    if missing or unknown or len(used) != len(set(used)):
        sys.exit(f"rig mismatch: unassigned {missing}, unknown {unknown}, or duplicates")

    # Normalize: face +Z, feet on y = 0, height 1, centred in x/z.
    rot = trimesh.transformations.rotation_matrix(FRONT_TO_Z[rig["front"]], [0, 1, 0])
    for m in parts.values():
        m.apply_transform(rot)
    allv = np.vstack([m.vertices for m in parts.values()])
    lo, hi = allv.min(axis=0), allv.max(axis=0)
    scale = 1.0 / (hi[1] - lo[1])
    shift = -np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])
    for m in parts.values():
        m.apply_translation(shift)
        m.apply_scale(scale)

    torso = merge([parts[i] for i in rig["slots"]["torso"]])
    tree = cKDTree(torso.vertices)
    tb = torso.bounds
    torso_joint = np.array([(tb[0][0] + tb[1][0]) / 2, tb[0][1], (tb[0][2] + tb[1][2]) / 2])

    nodes = {}  # node name -> (mesh, joint in figure space)
    for slot, ids in rig["slots"].items():
        if slot == "torso":
            continue
        if slot in SINGLE:
            mesh = merge([parts[i] for i in ids])
            nodes[SINGLE[slot]] = (mesh, seam_centre(mesh, tree))
            continue
        # Facing +Z the figure's left is +X.
        for side, sign in (("L", 1), ("R", -1)):
            group = [parts[i] for i in ids if np.sign(parts[i].centroid[0]) == sign]
            if not group:
                continue
            mesh = merge(group)
            nodes[f"{PAIRED[slot]}.{side}"] = (mesh, seam_centre(mesh, tree))

    scene = trimesh.Scene()
    scene.graph.update(frame_from=scene.graph.base_frame, frame_to="Root")
    torso.apply_translation(-torso_joint)
    scene.add_geometry(
        torso, node_name="Torso", geom_name="Torso_mesh", parent_node_name="Root",
        transform=trimesh.transformations.translation_matrix(torso_joint),
    )
    report = {"Torso": torso_joint.round(4).tolist()}
    for name, (mesh, joint) in sorted(nodes.items()):
        mesh.apply_translation(-joint)
        scene.add_geometry(
            mesh, node_name=name, geom_name=f"{name}_mesh", parent_node_name="Torso",
            transform=trimesh.transformations.translation_matrix(joint - torso_joint),
        )
        report[name] = joint.round(4).tolist()

    Path(out_path).write_bytes(jpeg_textures(scene.export(file_type="glb")))
    print(json.dumps({"figure": figure_id, "joints": report}, indent=1))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("figure_id")
    ap.add_argument("parts_dir")
    ap.add_argument("out")
    ap.add_argument("--rig", default=str(Path(__file__).parent.parent / "Prompts/3d/rig.json"))
    a = ap.parse_args()
    build(a.figure_id, a.parts_dir, a.out, a.rig)


if __name__ == "__main__":
    main()
