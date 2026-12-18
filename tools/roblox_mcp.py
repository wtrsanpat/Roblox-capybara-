#!/usr/bin/env python3
"""Call Roblox Studio MCP tools via the official local StudioMCP binary.

Usage:
  python3 roblox_mcp.py tools
  python3 roblox_mcp.py studios
  python3 roblox_mcp.py call <tool_name> '<json arguments>'

Requires Roblox Studio running with a place open and the MCP server
enabled in Studio's Assistant settings. StudioMCP is a stdio proxy:
  /Applications/RobloxStudio.app/Contents/MacOS/StudioMCP
It authenticates to Studio's local WebSocket host on 127.0.0.1:13469
using ~/Library/Roblox/StudioMCP/auth.token, so stdio is the supported
client transport (Claude Code / OpenCode configure it the same way).
"""
import json
import os
import queue
import subprocess
import sys
import threading

STUDIO_MCP = "/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP"
TIMEOUT = int(os.environ.get("ROBLOX_MCP_TIMEOUT", "120"))


class RobloxMCP:
    def __init__(self):
        self.proc = subprocess.Popen(
            [STUDIO_MCP],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            bufsize=1,
        )
        self.responses = queue.Queue()
        threading.Thread(target=self._reader, daemon=True).start()
        self._id = 0

    def _reader(self):
        for line in self.proc.stdout:
            line = line.strip()
            if not line:
                continue
            try:
                self.responses.put(json.loads(line))
            except json.JSONDecodeError:
                pass

    def _send(self, obj):
        self.proc.stdin.write(json.dumps(obj) + "\n")
        self.proc.stdin.flush()

    def _wait(self, want_id):
        while True:
            msg = self.responses.get(timeout=TIMEOUT)
            if msg.get("id") == want_id:
                return msg

    def request(self, method, params=None):
        self._id += 1
        req_id = self._id
        self._send({"jsonrpc": "2.0", "id": req_id, "method": method, "params": params or {}})
        return self._wait(req_id)

    def initialize(self):
        self.request(
            "initialize",
            {
                "protocolVersion": "2025-03-26",
                "capabilities": {},
                "clientInfo": {"name": "freemilk-roblox", "version": "1.0"},
            },
        )
        self._send({"jsonrpc": "2.0", "method": "notifications/initialized"})

    def close(self):
        self.proc.terminate()

    def __enter__(self):
        self.initialize()
        return self

    def __exit__(self, *exc):
        self.close()


def main(argv):
    if len(argv) < 2 or argv[1] in ("-h", "--help"):
        print(__doc__)
        return 2
    with RobloxMCP() as mcp:
        if argv[1] == "tools":
            result = mcp.request("tools/list")
            for tool in result.get("result", {}).get("tools", []):
                print(tool["name"])
        elif argv[1] == "studios":
            result = mcp.request("tools/call", {"name": "list_roblox_studios", "arguments": {}})
            print(json.dumps(result, indent=2))
        elif argv[1] == "call":
            if len(argv) < 3:
                print("usage: roblox_mcp.py call <tool> '<json args>'", file=sys.stderr)
                return 2
            args = json.loads(argv[3]) if len(argv) > 3 else {}
            result = mcp.request("tools/call", {"name": argv[2], "arguments": args})
            print(json.dumps(result, indent=2))
        else:
            print(f"unknown command: {argv[1]}", file=sys.stderr)
            return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
