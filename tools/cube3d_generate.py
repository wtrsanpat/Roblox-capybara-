#!/usr/bin/env python3
"""Generate a low-poly 3D model with Roblox's open-source Cube 3D (text-to-3D).

Cube 3D lives outside this repo, installed at ~/cube3d:

    ~/cube3d/cube              git clone of https://github.com/Roblox/cube
    ~/cube3d/cube/.venv        Python 3.12 virtualenv (torch + cube3d + pymeshlab)
    ~/cube3d/model_weights     shape_gpt.safetensors + shape_tokenizer.safetensors

The shape model writes a dense ~25k-face OBJ; this script decimates it with
pymeshlab to a low-poly face budget, then writes:

    assets/cube3d/<name>/output.obj   the low-poly OBJ (kept in this repo)
    assets/cube3d/<name>/output.glb   GLB for the Open Cloud upload
    <UPLOAD_DIR>/<name>.glb           copy in the approved Studio upload folder

Usage:
    python3 tools/cube3d_generate.py capybara
    python3 tools/cube3d_generate.py --all
    python3 tools/cube3d_generate.py grass --resolution 5 --faces 500
"""
import argparse
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets", "cube3d")
# Folder the Roblox Studio MCP permissions approved for asset uploads.
UPLOAD_DIR = "/Users/aryan/Documents/Ai Projects/Roblox capybara/assets/cube3d"

CUBE_DIR = os.path.expanduser("~/cube3d/cube")
CUBE_ROOT = os.path.expanduser("~/cube3d")
WEIGHTS = os.path.join(CUBE_ROOT, "model_weights")
VENV_PY = os.path.join(CUBE_DIR, ".venv", "bin", "python")
GPT_CKPT = os.path.join(WEIGHTS, "shape_gpt.safetensors")
TOKENIZER_CKPT = os.path.join(WEIGHTS, "shape_tokenizer.safetensors")
CONFIG_PATH = os.path.join(CUBE_ROOT, "configs", "cube3d.yaml")

# name: (prompt, resolution, target faces)
MODELS = {
    "capybara": (
        "a cute low poly capybara standing on four short legs, chunky rounded body, "
        "small ears, blunt snout, stylized game pet",
        6.0, 1800,
    ),
    "grass": (
        "a lush round tuft of many grass blades growing from one small clump, "
        "stylized low poly game pickup",
        5.0, 600,
    ),
    "lily": (
        "a low poly water lily with a white pink flower on a round lily pad, game pickup",
        5.0, 700,
    ),
    "reeds": (
        "a clump of several cattail reeds growing together from one base, "
        "stylized low poly game pickup",
        5.0, 700,
    ),
    "lotus": (
        "a low poly pink lotus flower in full bloom, game pickup",
        5.0, 700,
    ),
    "barn": (
        "a low poly red barn with a steep pitched roof, open hay door and loft window, "
        "stylized game building",
        6.0, 2200,
    ),
    "tree": (
        "a low poly stylized pine tree with a brown trunk and stacked green foliage",
        5.0, 900,
    ),
    "windmill": (
        "a low poly windmill with a cream tower, red roof and four wooden sails",
        5.0, 1600,
    ),
}


def generate(name: str, resolution: float, faces: int) -> int:
    prompt = MODELS[name][0]
    out_dir = os.path.join(ASSETS, name)
    os.makedirs(out_dir, exist_ok=True)
    raw_dir = os.path.join(out_dir, "raw")
    os.makedirs(raw_dir, exist_ok=True)
    cmd = [
        VENV_PY, "-m", "cube3d.generate",
        "--config-path", CONFIG_PATH,
        "--gpt-ckpt-path", GPT_CKPT,
        "--shape-ckpt-path", TOKENIZER_CKPT,
        "--prompt", prompt,
        "--resolution-base", str(resolution),
        "--output-dir", raw_dir,
    ]
    print(" ".join(cmd), flush=True)
    code = subprocess.call(cmd, cwd=CUBE_DIR)
    if code != 0:
        return code
    raw_obj = os.path.join(raw_dir, "output.obj")
    if not os.path.exists(raw_obj):
        print(f"{name}: Cube 3D did not write {raw_obj}", file=sys.stderr)
        return 1
    return decimate_and_export(name, raw_obj, out_dir, faces)


def decimate_and_export(name: str, raw_obj: str, out_dir: str, faces: int) -> int:
    """Decimate the dense Cube 3D OBJ down to a low-poly mesh and export GLB."""
    script = os.path.join(ROOT, "tools", "cube3d_postprocess.py")
    code = subprocess.call([VENV_PY, script, raw_obj, out_dir, str(faces)])
    if code != 0:
        return code
    glb = os.path.join(out_dir, "output.glb")
    if os.path.isdir(UPLOAD_DIR):
        os.makedirs(UPLOAD_DIR, exist_ok=True)
        shutil.copyfile(glb, os.path.join(UPLOAD_DIR, name + ".glb"))
        print(f"Copied {name}.glb to {UPLOAD_DIR}")
    else:
        print(f"NOTE: approved upload folder is missing: {UPLOAD_DIR}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("name", nargs="?", help="model name (" + ", ".join(MODELS) + ")")
    parser.add_argument("--all", action="store_true", help="generate every model")
    parser.add_argument("--resolution", type=float, help="override resolution_base (4-9)")
    parser.add_argument("--faces", type=int, help="override the low-poly face budget")
    parser.add_argument("--post-only", action="store_true", help="re-decimate the existing raw OBJ")
    args = parser.parse_args()

    names = list(MODELS) if args.all else ([args.name] if args.name else [])
    if not names:
        print("Pick a model: " + ", ".join(MODELS) + " (or --all)", file=sys.stderr)
        return 1
    for n in names:
        if n not in MODELS:
            print(f"Unknown model {n!r}. Known: " + ", ".join(MODELS), file=sys.stderr)
            return 1
    for n in names:
        prompt, res, faces = MODELS[n]
        res = args.resolution or res
        faces = args.faces or faces
        if args.post_only:
            raw = os.path.join(ASSETS, n, "raw", "output.obj")
            code = decimate_and_export(n, raw, os.path.join(ASSETS, n), faces)
        else:
            print(f"=== {n}: {prompt} (res {res}, {faces} faces)", flush=True)
            code = generate(n, res, faces)
        if code != 0:
            print(f"{n}: failed with code {code}", file=sys.stderr)
            return code
    return 0


if __name__ == "__main__":
    sys.exit(main())
