#!/usr/bin/env python3
"""Suggest a part-to-slot mapping for Prompts/3d/rig.json.

Groups SAMPart3D parts into limbs by contact: the torso is the part with the
most contact, the rest splits into connected groups once it is removed, and
each group gets a slot from where it sits (high and central = head, low =
legs, behind = tail, sides = arms, or wings when they rise above the
shoulders). Check the result against <id>_scale<X>_views.png before use.

Usage: suggest_rig.py <parts.glb> <front: +X|-X|+Z|-Z>
Needs: trimesh, numpy, scipy.
"""
import json
import sys
from collections import defaultdict

import numpy as np
import trimesh
from scipy.spatial import cKDTree

from build_figure import FRONT_TO_Z

TOUCH = 0.01
MIN_CONTACT = 6


def main(path, front):
    src = trimesh.load(path)
    rot = trimesh.transformations.rotation_matrix(FRONT_TO_Z[front], [0, 1, 0])
    parts = {}
    for name in src.graph.nodes_geometry:
        transform, geom = src.graph[name]
        m = src.geometry[geom].copy()
        m.apply_transform(rot @ transform)
        parts[int(name.split("_")[-1])] = m
    allv = np.vstack([m.vertices for m in parts.values()])
    lo, hi = allv.min(axis=0), allv.max(axis=0)
    h = hi[1] - lo[1]

    trees = {i: cKDTree(m.vertices) for i, m in parts.items()}
    contact = defaultdict(dict)
    for a in parts:
        for b in parts:
            if a < b:
                d, _ = trees[b].query(parts[a].vertices, distance_upper_bound=TOUCH)
                k = int(np.isfinite(d).sum())
                if k >= MIN_CONTACT:
                    contact[a][b] = contact[b][a] = k

    # Torso: the big part in the middle with the most contact.
    centre = (lo + hi) / 2
    def torso_score(i):
        m = parts[i]
        inside = np.all((m.bounds[0] <= centre + 0.1 * h) & (m.bounds[1] >= centre - 0.1 * h))
        return (inside, sum(contact[i].values()) * len(m.faces))
    torso = max(parts, key=torso_score)
    torso_set = {torso}
    tb = parts[torso].bounds

    def classify(g):
        v = np.vstack([parts[i].vertices for i in g])
        c = v.mean(axis=0)
        gmin, gmax = v.min(axis=0), v.max(axis=0)
        side = abs(c[0] - centre[0])
        if gmax[1] >= hi[1] - 0.03 * h and side < 0.15 * h:
            return "head", c
        if c[2] < tb[0][2] + 0.05 * h and side < 0.3 * h:
            return "tail", c
        if gmin[1] <= lo[1] + 0.05 * h and side > 0.02 * h:
            return "back", c
        if side > 0.1 * h:
            return ("extra" if gmax[1] > tb[1][1] + 0.05 * h else "front"), c
        if (c[1] - lo[1]) / h > 0.65:
            return "head", c
        return "torso", c

    def grow_torso():
        nonlocal tb
        changed = True
        while changed:
            changed = False
            for t in list(torso_set):
                for b in contact[t]:
                    if b not in torso_set and classify([b])[0] == "torso":
                        torso_set.add(b)
                        changed = True
        v = np.vstack([parts[i].vertices for i in torso_set])
        tb = np.array([v.min(axis=0), v.max(axis=0)])

    grow_torso()

    # Limbs hang off the torso: each part joins the neighbour it touches most
    # on a maximum-contact spanning tree grown from the torso. Torso-looking
    # limbs join the torso and the tree is grown again.
    while True:
        parent = {}
        frontier = {(-k, t, b) for t in torso_set for b, k in contact[t].items() if b not in torso_set}
        while frontier:
            k, a, b = min(frontier)
            frontier = {f for f in frontier if f[2] != b}
            if b in parent or b in torso_set:
                continue
            parent[b] = a
            frontier |= {(-kk, b, c) for c, kk in contact[b].items() if c not in parent and c not in torso_set}
        def root(p):
            while parent[p] not in torso_set:
                p = parent[p]
            return p
        groups = defaultdict(list)
        for p in parent:
            groups[root(p)].append(p)
        loose = [p for p in parts if p not in parent and p not in torso_set]
        labelled = {r: classify(g) for r, g in groups.items()}
        grown = [r for r, (slot, _) in labelled.items() if slot == "torso"]
        if not grown:
            break
        torso_set |= set(grown)
        tb = np.array([np.vstack([parts[i].vertices for i in torso_set]).min(axis=0),
                       np.vstack([parts[i].vertices for i in torso_set]).max(axis=0)])

    slots = defaultdict(list)
    for r, g in groups.items():
        slot, c = labelled[r]
        print(f"limb {sorted(g)} -> {slot}  centre {np.round(c, 2)}", file=sys.stderr)
        slots[slot] += g
    for p in loose:
        slot, c = classify([p])
        print(f"loose {p} -> {slot}  centre {np.round(c, 2)}", file=sys.stderr)
        slots[slot].append(p)
    slots["torso"] = sorted(torso_set | set(slots.get("torso", [])))
    print(json.dumps({k: sorted(v) for k, v in slots.items()}))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
