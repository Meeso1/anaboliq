#!/usr/bin/env python3
"""
Project-scoped MCP server (`unsandboxed_ops`) for executing pre-defined
commands that require running outside Zed's Bubblewrap (`bwrap`) sandbox
(such as local Git index/ref mutations).

SECURITY NOTE:
- Lives inside `.agents/tools/unsandboxed_ops/` and is protected by `always_confirm`
  rules in `.zed/settings.json` so the agent cannot modify any file in this
  folder without explicit user approval.
- Executed in an isolated `uv` environment (`uv run --project ...`).
- Never expose arbitrary shell execution or `git push` here. Only add
  structured, pre-defined operations.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any, Callable


def _find_repo_root(start_path: Path) -> Path:
    """Walk up from start_path until we find a directory containing .git."""
    current = start_path.resolve()
    for parent in [current] + list(current.parents):
        if (parent / ".git").is_dir():
            return parent
    raise RuntimeError(
        f"Could not find repository root (no .git directory found) starting from {start_path}"
    )


REPO_ROOT = _find_repo_root(Path(__file__))

ToolHandler = Callable[[dict[str, Any]], str]
TOOLS: dict[str, dict[str, Any]] = {}
HANDLERS: dict[str, ToolHandler] = {}


def register_tool(
    name: str,
    description: str,
    properties: dict[str, Any],
    required: list[str] | None = None,
) -> Callable[[ToolHandler], ToolHandler]:
    def decorator(fn: ToolHandler) -> ToolHandler:
        TOOLS[name] = {
            "name": name,
            "description": description,
            "inputSchema": {
                "type": "object",
                "properties": properties,
                "required": required or [],
            },
        }
        HANDLERS[name] = fn
        return fn

    return decorator


def _run_cmd(argv: list[str], extra_env: dict[str, str] | None = None) -> str:
    env = os.environ.copy()
    env["GIT_EDITOR"] = "true"
    env["GIT_TERMINAL_PROMPT"] = "0"
    if extra_env:
        env.update(extra_env)

    proc = subprocess.run(
        argv,
        cwd=str(REPO_ROOT),
        env=env,
        capture_output=True,
        text=True,
        timeout=60,
    )
    output = (proc.stdout or "") + (proc.stderr or "")
    if proc.returncode != 0:
        raise RuntimeError(
            f"Command {argv!r} exited with code {proc.returncode}:\n{output.strip()}"
        )
    return output.strip() or "OK"


@register_tool(
    name="git_add",
    description="Stage files in the anaboliq repository for commit.",
    properties={
        "paths": {
            "type": "array",
            "items": {"type": "string"},
            "description": "Repo-relative file or directory paths to stage (e.g. ['AGENTS.md', 'docs/']).",
        }
    },
    required=["paths"],
)
def handle_git_add(args: dict[str, Any]) -> str:
    paths = args.get("paths") or []
    if not isinstance(paths, list) or not paths:
        raise ValueError("'paths' must be a non-empty list of strings.")
    for p in paths:
        if not isinstance(p, str) or p.startswith("-"):
            raise ValueError(f"Invalid path argument: {p!r}")
    _run_cmd(["git", "add", "--", *paths])
    return _run_cmd(["git", "--no-optional-locks", "status", "--short"])


@register_tool(
    name="git_commit",
    description="Create a local Git commit in the anaboliq repository.",
    properties={
        "message": {
            "type": "string",
            "description": "Commit message.",
        },
        "amend": {
            "type": "boolean",
            "description": "Whether to amend the previous commit (default: false).",
        },
    },
    required=["message"],
)
def handle_git_commit(args: dict[str, Any]) -> str:
    message = (args.get("message") or "").strip()
    if not message:
        raise ValueError("'message' must be a non-empty string.")
    cmd = ["git", "commit", "-m", message]
    if args.get("amend") is True:
        cmd.append("--amend")
    return _run_cmd(cmd)


@register_tool(
    name="git_branch",
    description="Manage or switch local Git branches in the anaboliq repository.",
    properties={
        "action": {
            "type": "string",
            "enum": ["list", "create", "switch", "delete"],
            "description": "Branch operation to perform.",
        },
        "name": {
            "type": "string",
            "description": "Branch name (required for create, switch, delete).",
        },
    },
    required=["action"],
)
def handle_git_branch(args: dict[str, Any]) -> str:
    action = args.get("action")
    name = (args.get("name") or "").strip()
    if action == "list":
        return _run_cmd(["git", "--no-pager", "branch", "-vv"])
    if not name or name.startswith("-"):
        raise ValueError("A valid branch 'name' is required.")
    if action == "create":
        return _run_cmd(["git", "switch", "-c", name])
    if action == "switch":
        return _run_cmd(["git", "switch", name])
    if action == "delete":
        return _run_cmd(["git", "branch", "-d", name])
    raise ValueError(f"Unsupported action: {action!r}")


@register_tool(
    name="git_restore",
    description="Unstage files or restore working tree files in the anaboliq repository.",
    properties={
        "staged": {
            "type": "boolean",
            "description": "If true, unstage index changes (`git restore --staged`). If false, restore working tree files.",
        },
        "paths": {
            "type": "array",
            "items": {"type": "string"},
            "description": "Repo-relative paths to restore.",
        },
    },
    required=["staged", "paths"],
)
def handle_git_restore(args: dict[str, Any]) -> str:
    paths = args.get("paths") or []
    if not isinstance(paths, list) or not paths:
        raise ValueError("'paths' must be a non-empty list of strings.")
    for p in paths:
        if not isinstance(p, str) or p.startswith("-"):
            raise ValueError(f"Invalid path argument: {p!r}")
    cmd = ["git", "restore"]
    if args.get("staged") is True:
        cmd.append("--staged")
    cmd.extend(["--", *paths])
    return _run_cmd(cmd)


def _send(msg: dict[str, Any]) -> None:
    sys.stdout.write(json.dumps(msg) + "\n")
    sys.stdout.flush()


def _handle_request(req: dict[str, Any]) -> None:
    method = req.get("method")
    req_id = req.get("id")
    params = req.get("params") or {}

    if req_id is None:
        return

    try:
        if method == "initialize":
            client_version = params.get("protocolVersion") or "2024-11-05"
            _send(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "result": {
                        "protocolVersion": client_version,
                        "capabilities": {"tools": {}},
                        "serverInfo": {
                            "name": "unsandboxed_ops",
                            "version": "0.1.0",
                        },
                    },
                }
            )
        elif method == "ping":
            _send({"jsonrpc": "2.0", "id": req_id, "result": {}})
        elif method == "tools/list":
            _send(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "result": {"tools": list(TOOLS.values())},
                }
            )
        elif method == "tools/call":
            tool_name = params.get("name")
            tool_args = params.get("arguments") or {}
            handler = HANDLERS.get(tool_name)
            if handler is None:
                _send(
                    {
                        "jsonrpc": "2.0",
                        "id": req_id,
                        "result": {
                            "content": [
                                {
                                    "type": "text",
                                    "text": f"Unknown tool: {tool_name}",
                                }
                            ],
                            "isError": True,
                        },
                    }
                )
                return
            try:
                output = handler(tool_args)
                _send(
                    {
                        "jsonrpc": "2.0",
                        "id": req_id,
                        "result": {
                            "content": [{"type": "text", "text": output}],
                            "isError": False,
                        },
                    }
                )
            except Exception as tool_err:
                _send(
                    {
                        "jsonrpc": "2.0",
                        "id": req_id,
                        "result": {
                            "content": [
                                {"type": "text", "text": f"Error: {tool_err}"}
                            ],
                            "isError": True,
                        },
                    }
                )
        else:
            _send(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "error": {
                        "code": -32601,
                        "message": f"Method not found: {method}",
                    },
                }
            )
    except Exception as exc:
        _send(
            {
                "jsonrpc": "2.0",
                "id": req_id,
                "error": {"code": -32603, "message": str(exc)},
            }
        )


def main() -> None:
    for raw_line in sys.stdin:
        line = raw_line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except json.JSONDecodeError:
            continue
        if isinstance(msg, dict):
            _handle_request(msg)


if __name__ == "__main__":
    main()
