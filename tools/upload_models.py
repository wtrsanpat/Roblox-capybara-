#!/usr/bin/env python3
"""Upload the Cube 3D GLBs with Open Cloud and insert them into the Studio place.

Runs through the Roblox Studio MCP bridge (tools/roblox_mcp.py):

    open_cloud_invoke POST /assets/v1/assets   (assetType Model)
    poll GET /assets/v1/operations/<id>
    insert_asset into ReplicatedStorage.CapybaraFarmModels

Usage:
    python3 tools/upload_models.py [name ...]
"""
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from roblox_mcp import RobloxMCP  # noqa: E402

# The upload folder Roblox Studio approved for this creator.
UPLOAD_DIR = "/Users/aryan/Documents/Ai Projects/Roblox capybara/assets/cube3d"
CREATOR_USER_ID = "11997998528"
PARENT_PATH = "ReplicatedStorage.CapybaraFarmModels"

def parse_json(text: str):
    i = text.find("{")
    if i < 0:
        return None
    try:
        return json.loads(text[i:])
    except Exception:
        return None


MODELS = {
    "capybara": "Low-poly Cube 3D capybara pet",
    "barn": "Low-poly Cube 3D red barn",
    "grass": "Low-poly Cube 3D grass clump (Fresh Grass food)",
    "lily": "Low-poly Cube 3D water lily (Water Lily food)",
    "lotus": "Low-poly Cube 3D lotus bloom (Lotus Bloom food)",
    "reeds": "Low-poly Cube 3D reed stalks (Reeds food)",
    "tree": "Low-poly Cube 3D pine tree",
    "windmill": "Low-poly Cube 3D windmill",
}


def main() -> int:
    names = sys.argv[1:] or list(MODELS)
    asset_ids_file = os.path.join(HERE, "model_assets.json")
    assets = {}
    if os.path.exists(asset_ids_file):
        with open(asset_ids_file, "r", encoding="utf-8") as f:
            assets = json.load(f)
    with RobloxMCP() as mcp:
        def raw_call(tool, args):
            resp = mcp.request("tools/call", {"name": tool, "arguments": args}, )
            try:
                text = "".join(c.get("text", "") for c in resp["result"]["content"])
            except Exception:
                text = json.dumps(resp)
            return text, resp.get("result", {}).get("isError", False) or "error" in resp

        studios_text, _ = raw_call("list_roblox_studios", {})
        studios = json.loads(studios_text).get("studios", [])
        if not studios:
            print("No Studio connected")
            return 1
        studio_id = studios[0]["id"]

        for name in names:
            path = os.path.join(UPLOAD_DIR, name + ".glb")
            if not os.path.exists(path):
                print(f"missing {path}")
                return 1
            if name in assets and assets[name]:
                print(f"{name}: already uploaded as {assets[name]}")
            else:
                body = json.dumps({
                    "request": {
                        "assetType": "Model",
                        "displayName": name,
                        "description": MODELS.get(name, name),
                        "creationContext": {"creator": {"userId": CREATOR_USER_ID}},
                    }
                })
                text, is_err = raw_call("open_cloud_invoke", {
                    "method": "POST",
                    "endpoint": "/assets/v1/assets",
                    "body": body,
                    "files": [{"name": "fileContent", "path": path}],
                    "scopes": ["asset:read", "asset:write"],
                })
                print(f"{name}: upload -> {text[:220]}")
                op = parse_json(text)
                if not op:
                    print("  could not parse upload response")
                    continue
                op_id = op.get("operationId") or op.get("operation", {}).get("operationId")
                if op.get("path") and not op_id:
                    op_id = op["path"].rsplit("/", 1)[-1]
                if not op_id:
                    print("  no operationId in response")
                    continue
                asset_id = None
                for _ in range(40):
                    time.sleep(3)
                    poll_text, _ = raw_call("open_cloud_invoke", {
                        "method": "GET",
                        "endpoint": "/assets/v1/operations/" + op_id,
                        "scopes": ["asset:read"],
                    })
                    poll = parse_json(poll_text)
                    if not poll:
                        continue
                    if poll.get("done"):
                        resp_obj = poll.get("response", {})
                        asset_id = resp_obj.get("assetId")
                        state = (resp_obj.get("moderationResult") or {}).get("moderationState")
                        print(f"  done: assetId={asset_id} moderation={state}")
                        break
                if not asset_id:
                    print(f"  {name}: upload did not finish with an assetId")
                    continue
                assets[name] = str(asset_id)
                with open(asset_ids_file, "w", encoding="utf-8") as f:
                    json.dump(assets, f, indent=2)

            # insert into the place
            text, is_err = raw_call("insert_asset", {
                "assetId": str(assets[name]),
                "assetType": "Model",
                "assetName": name,
                "parentPath": PARENT_PATH,
                "datamodel_type": "Edit",
                "studio_id": studio_id,
            })
            print(f"{name}: insert -> {text[:400]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
