"""Print an Obsidian vault's note graph as JSON with a force-directed layout.

Usage: vaultgraph.py VAULT_DIR ASPECT
"""
import json
import os
import re
import sys

import numpy as np

SKIP_DIRS = {".obsidian", ".git", ".trash", "backups"}
LINK = re.compile(r"\[\[([^\]|#^]+)")
GROUP = re.compile(r'^path:"([^"]+)"$')


def read_notes(vault):
    notes = []
    for base, dirs, files in os.walk(vault):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS)
        for f in sorted(files):
            if f.endswith(".md"):
                rel = os.path.relpath(os.path.join(base, f), vault)
                notes.append(rel[:-3])
    return notes


def read_groups(vault):
    try:
        with open(os.path.join(vault, ".obsidian", "graph.json"), encoding="utf-8") as fh:
            groups = json.load(fh).get("colorGroups", [])
    except (OSError, ValueError):
        return []
    out = []
    for g in groups:
        m = GROUP.match(g.get("query", "").strip())
        if m:
            out.append((m.group(1), "#%06x" % g["color"]["rgb"]))
    return out


def layout(n, edges, aspect, iterations=900):
    rng = np.random.default_rng(7)
    pos = rng.random((n, 2)) * [aspect, 1.0]
    if n < 2:
        return np.full((n, 2), 0.5)
    k = np.sqrt(aspect / n) * 0.55
    center = np.array([aspect / 2, 0.5])
    e = np.array(edges, dtype=int).reshape(-1, 2)
    t = 0.12 * aspect
    for _ in range(iterations):
        delta = pos[:, None, :] - pos[None, :, :]
        dist = np.linalg.norm(delta, axis=2) + 1e-9
        disp = (delta / dist[..., None] * (k * k / dist)[..., None]).sum(axis=1)
        if len(e):
            d = pos[e[:, 0]] - pos[e[:, 1]]
            dl = np.linalg.norm(d, axis=1)[:, None] + 1e-9
            f = d / dl * (dl * dl / k)
            np.add.at(disp, e[:, 0], -f)
            np.add.at(disp, e[:, 1], f)
        # elliptical gravity keeps the cloud matching the box aspect
        disp -= (pos - center) / [aspect, 1.0] * np.linalg.norm((pos - center) / [aspect, 1.0], axis=1)[:, None] * 2.5 / k
        length = np.linalg.norm(disp, axis=1)[:, None] + 1e-9
        pos += disp / length * np.minimum(length, t)
        t = max(t * 0.993, 0.002)
    lo, hi = pos.min(axis=0), pos.max(axis=0)
    return (pos - lo) / np.maximum(hi - lo, 1e-9)


def main():
    vault, aspect = sys.argv[1], float(sys.argv[2])
    notes = read_notes(vault)
    by_name = {}
    for i, rel in enumerate(notes):
        by_name.setdefault(os.path.basename(rel).lower(), i)
        by_name.setdefault(rel.lower(), i)

    edges = set()
    for i, rel in enumerate(notes):
        with open(os.path.join(vault, rel + ".md"), encoding="utf-8", errors="ignore") as fh:
            text = fh.read()
        for target in LINK.findall(text):
            t = target.strip().lower().removesuffix(".md")
            j = by_name.get(t, by_name.get(os.path.basename(t)))
            if j is not None and j != i:
                edges.add((min(i, j), max(i, j)))
    edges = sorted(edges)

    degree = [0] * len(notes)
    for a, b in edges:
        degree[a] += 1
        degree[b] += 1

    groups = read_groups(vault)
    linked = [i for i in range(len(notes)) if degree[i]]
    orphans = [i for i in range(len(notes)) if not degree[i]]
    index = {old: new for new, old in enumerate(linked)}
    sub = layout(len(linked), [(index[a], index[b]) for a, b in edges], aspect)
    pos = np.zeros((len(notes), 2))
    for i in linked:
        pos[i] = [sub[index[i], 0], sub[index[i], 1] * 0.9]
    for slot, i in enumerate(orphans):
        pos[i] = [slot / max(len(orphans) - 1, 1) * 0.25, 1.0]
    nodes = []
    for i, rel in enumerate(notes):
        color = next((c for prefix, c in groups if rel == prefix or rel.startswith(prefix + "/")), "")
        nodes.append({"name": os.path.basename(rel), "path": rel, "x": round(float(pos[i, 0]), 4),
                      "y": round(float(pos[i, 1]), 4), "deg": degree[i], "color": color})
    json.dump({"nodes": nodes, "edges": edges}, sys.stdout, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
