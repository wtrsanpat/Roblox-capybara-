#!/usr/bin/env python3
"""Decimate a Cube 3D OBJ to a low-poly mesh and write output.obj + output.glb.

Runs inside the Cube 3D virtualenv (pymeshlab + trimesh are installed there).

Usage: cube3d_postprocess.py <raw.obj> <out_dir> <target_faces>
"""
import os
import sys

import pymeshlab
import trimesh


def main() -> int:
    raw, out_dir, target = sys.argv[1], sys.argv[2], int(sys.argv[3])
    os.makedirs(out_dir, exist_ok=True)
    obj_path = os.path.join(out_dir, "output.obj")
    glb_path = os.path.join(out_dir, "output.glb")
    if not os.path.exists(raw):
        print(f"missing raw mesh {raw}", file=sys.stderr)
        return 1

    ms = pymeshlab.MeshSet()
    ms.load_new_mesh(raw)
    before = ms.current_mesh().face_number()
    ms.meshing_remove_duplicate_vertices()
    ms.meshing_remove_null_faces()
    ms.meshing_remove_folded_faces()
    if before > target:
        ms.meshing_decimation_quadric_edge_collapse(
            targetfacenum=target,
            qualitythr=0.5,
            preservenormal=True,
            preservetopology=False,
            planarquadric=True,
            optimalplacement=True,
            autoclean=True,
        )
    after = ms.current_mesh().face_number()
    ms.save_current_mesh(obj_path)
    print(f"decimated {before} -> {after} faces, wrote {obj_path}")

    mesh = trimesh.load(obj_path, force="mesh")
    # Cube 3D's mesh is Y-up and roughly 1 unit wide; keep it, scale in Studio.
    mesh.export(glb_path)
    extents = mesh.extents
    print(f"GLB {glb_path}: {len(mesh.faces)} tris, extents {extents[0]:.3f} x {extents[1]:.3f} x {extents[2]:.3f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
