#!/usr/bin/env python3
"""Push src/ Luau into the open Roblox Studio place via the Studio MCP bridge.

Usage:
    python3 tools/sync_to_studio.py            # sync every script
    python3 tools/sync_to_studio.py --check    # only loadstring-check the sources

Layout mapping:
    src/shared/*.luau          -> ReplicatedStorage.CapybaraFarm.Shared (ModuleScript)
    src/server/*.luau          -> ServerScriptService.CapybaraFarm (ModuleScript)
    src/server/*.server.luau   -> ServerScriptService.CapybaraFarm (Script)
    src/client/*.luau          -> StarterPlayer.StarterPlayerScripts.CapybaraFarmClient (ModuleScript)
    src/client/*.client.luau   -> StarterPlayer.StarterPlayerScripts.CapybaraFarmClient (LocalScript)
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from roblox_mcp import RobloxMCP  # noqa: E402

ROOT = os.path.dirname(HERE)
SRC = os.path.join(ROOT, "src")

# Kept in a few batches so one execute_luau call never freezes Studio for long.
BATCHES = [
    ["shared/Config.luau", "shared/Format.luau"],
    ["server/TemplateStore.luau", "server/PadService.luau", "server/Main.server.luau"],
    ["server/FarmService.luau"],
    ["server/WorldBuilder.luau"],
    ["client/Hud.luau", "client/Main.client.luau"],
]

BATCH_WRAPPERS = [
    ("ReplicatedStorage", [
        "        \"shared/Config.luau\", \"shared/Format.luau\"",
    ]),
]


def luau_str(text: str) -> str:
    # JSON string escaping is valid Luau string literal syntax.
    return json.dumps(text, ensure_ascii=False)


def entry_for(rel: str):
    with open(os.path.join(SRC, rel), "r", encoding="utf-8") as f:
        source = f.read()
    name = os.path.basename(rel)
    if name.endswith(".server.luau"):
        return ("server", name[: -len(".server.luau")], "Script", source)
    if name.endswith(".client.luau"):
        return ("client", name[: -len(".client.luau")], "LocalScript", source)
    return (rel.split("/")[0], name[: -len(".luau")], "ModuleScript", source)


PRELUDE = """
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SS = game:GetService("ServerStorage")
local SP = game:GetService("StarterPlayer")
local function ensureFolder(parent, name)
	local inst = parent:FindFirstChild(name)
	if not inst then
		inst = Instance.new("Folder")
		inst.Name = name
		inst.Parent = parent
	end
	return inst
end
local RSF = ensureFolder(RS, "CapybaraFarm")
local Shared = ensureFolder(RSF, "Shared")
local SSF = ensureFolder(SSS, "CapybaraFarm")
local SST = ensureFolder(SS, "CapybaraFarm")
ensureFolder(SST, "Templates")
local SPS = SP:FindFirstChild("StarterPlayerScripts")
local ClientF = ensureFolder(SPS, "CapybaraFarmClient")
local function write(parent, name, className, source)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= className then
		s:Destroy()
		s = nil
	end
	if not s then
		s = Instance.new(className)
		s.Name = name
		s.Parent = parent
	end
	s.Source = source
	return name
end
"""


def build_batch(files):
    lines = [PRELUDE]
    names = []
    for rel in files:
        service, name, class_name, source = entry_for(rel)
        parent_expr = {
            "shared": "Shared",
            "server": "SSF",
            "client": "ClientF",
        }[service]
        lines.append(f"write({parent_expr}, {luau_str(name)}, {luau_str(class_name)}, {luau_str(source)})")
        names.append(name)
    lines.append("return 'synced " + ", ".join(names) + "'")
    return "\n".join(lines)


def build_check(files):
    """A Luau script that loadstring-compiles every source (syntax check only)."""
    lines = ["local errors = {}"]
    for rel in files:
        with open(os.path.join(SRC, rel), "r", encoding="utf-8") as f:
            source = f.read()
        lines.append(
            "do local f, err = loadstring(" + luau_str(source) + ", " + luau_str("@" + rel) + "); "
            "if not f then table.insert(errors, tostring(err)) end end"
        )
    lines.append("return #errors == 0 and 'syntax ok' or table.concat(errors, ' | ')")
    return "\n".join(lines)


def main() -> int:
    check_only = "--check" in sys.argv
    all_files = [f for batch in BATCHES for f in batch]
    with RobloxMCP() as mcp:
        def call(tool, args):
            resp = mcp.request("tools/call", {"name": tool, "arguments": args})
            try:
                text = "".join(c.get("text", "") for c in resp["result"]["content"])
            except Exception:
                text = json.dumps(resp)
            is_err = resp.get("result", {}).get("isError", False) or "error" in resp
            return text, is_err

        studios_text, _ = call("list_roblox_studios", {})
        data = json.loads(studios_text)
        studios = data.get("studios", [])
        if not studios:
            print("No Roblox Studio instances are connected. Open Studio with a place open.")
            return 1
        studio_id = studios[0]["id"]
        print(f"Studio: {studios[0].get('name')} ({studio_id})")

        if check_only:
            text, is_err = call("execute_luau", {
                "code": build_check(all_files),
                "datamodel_type": "Edit",
                "studio_id": studio_id,
            })
            print(text[:4000])
            return 1 if is_err else 0

        for i, batch in enumerate(BATCHES):
            code = build_batch(batch)
            text, is_err = call("execute_luau", {
                "code": code,
                "datamodel_type": "Edit",
                "studio_id": studio_id,
            })
            print(f"batch {i + 1}/{len(BATCHES)}: {text[:600]}")
            if is_err:
                print("stopping: execute_luau failed")
                return 1
            # let Studio breathe between batches
            call("execute_luau", {
                "code": "task.wait(0.2); return 'ok'",
                "datamodel_type": "Edit",
                "studio_id": studio_id,
            })
        # a waypoint so the user can undo the sync in Studio
        call("execute_luau", {
            "code": "game:GetService('ChangeHistoryService'):SetWaypoint('Capybara Farm source sync'); return 'waypoint set'",
            "datamodel_type": "Edit",
            "studio_id": studio_id,
        })
    return 0


if __name__ == "__main__":
    sys.exit(main())
