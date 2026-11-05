#!/usr/bin/env python3
"""
Session history CLI for OpenCode.

Query the local OpenCode database to list sessions, view message history,
and search across conversations. Runs as a standalone CLI, not an MCP tool,
so it does not consume model context.

Usage:
  uv run --project .agents/unsandboxed_ops python .agents/unsandboxed_ops/session_cli.py list [--limit N]
  uv run --project .agents/unsandboxed_ops python .agents/unsandboxed_ops/session_cli.py show SESSION_ID [--limit N]
  uv run --project .agents/unsandboxed_ops python .agents/unsandboxed_ops/session_cli.py search QUERY [--limit N]
"""

from __future__ import annotations

import argparse
import json
import sqlite3
import sys
import textwrap
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

DEFAULT_DB = Path.home() / ".local" / "share" / "opencode" / "opencode.db"

# ── helpers ──────────────────────────────────────────────────────────


def _open_db(path: str) -> sqlite3.Connection:
    db = Path(path).expanduser().resolve()
    if not db.exists():
        print(f"Database not found: {db}", file=sys.stderr)
        sys.exit(1)
    conn = sqlite3.connect(str(db))
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    return conn


def _ts(ms: int | None) -> str:
    """Format a Unix-ms timestamp as a human-readable local time."""
    if ms is None:
        return "—"
    dt = datetime.fromtimestamp(ms / 1000, tz=timezone.utc).astimezone()
    return dt.strftime("%Y-%m-%d %H:%M")


def _ellipsis(text: str, max_len: int = 120) -> str:
    return text if len(text) <= max_len else text[: max_len - 3] + "..."


def _extract_text_from_data(data_json: str) -> str:
    """Pull human-readable text out of a session_message.data JSON blob."""
    try:
        obj = json.loads(data_json)
    except json.JSONDecodeError:
        return ""

    # User message
    if "text" in obj and isinstance(obj["text"], str):
        return obj["text"]

    # System message
    if "content" not in obj or not isinstance(obj["content"], list):
        # Idle messages have a "reason" field
        reason = obj.get("reason")
        if isinstance(reason, str):
            return f"[idle: {reason}]"
        return ""

    # Assistant message — walk content blocks
    parts: list[str] = []
    for block in obj["content"]:
        if not isinstance(block, dict):
            continue
        btype = block.get("type")
        text = block.get("text")
        if isinstance(text, str) and text.strip():
            if btype == "reasoning":
                parts.append(f"[reasoning] {text.strip()}")
            elif btype == "text":
                parts.append(text.strip())
            elif btype == "tool_call":
                tool = block.get("toolName", "?")
                parts.append(f"[tool: {tool}]")
            elif btype == "tool_result":
                parts.append("[tool result]")
        elif btype == "tool_call":
            tool = block.get("toolName", "?")
            parts.append(f"[tool: {tool}]")

    pieces = [p for p in parts if p.strip()]
    return " ".join(pieces) if pieces else "[no text]"


# ── commands ──────────────────────────────────────────────────────────


def cmd_list(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    rows = conn.execute(
        """
        SELECT sv.id, sv.title, sv.slug, sv.model, sv.time_created, sv.time_updated,
               sv.time_archived,
               (SELECT COUNT(*) FROM session_message sm WHERE sm.session_id = sv.id) AS msg_count
        FROM session_v2 sv
        WHERE sv.parent_id IS NULL
        ORDER BY sv.time_updated DESC
        LIMIT ?
        """,
        (args.limit,),
    ).fetchall()

    if not rows:
        print("No sessions found.")
        return

    print(f"{'ID':<34} {'Updated':<16} {'Msgs':>5}  Title")
    print("-" * 100)
    for r in rows:
        title = r["title"] or r["slug"] or "(untitled)"
        mid = r["id"]
        updated = _ts(r["time_updated"])
        count = r["msg_count"]
        print(f"{mid:<34} {updated:<16} {count:>5}  {title}")


def cmd_show(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    session = conn.execute(
        "SELECT id, title, slug, time_created, time_updated FROM session_v2 WHERE id = ?",
        (args.session_id,),
    ).fetchone()

    if session is None:
        print(f"Session not found: {args.session_id}", file=sys.stderr)
        sys.exit(1)

    title = session["title"] or session["slug"] or "(untitled)"
    print(f"Session: {title}")
    print(f"ID:      {session['id']}")
    print(f"Created: {_ts(session['time_created'])}")
    print(f"Updated: {_ts(session['time_updated'])}")
    print()

    rows = conn.execute(
        """
        SELECT type, seq, time_created, data
        FROM session_message
        WHERE session_id = ?
        ORDER BY seq
        LIMIT ?
        """,
        (args.session_id, args.limit),
    ).fetchall()

    if not rows:
        print("No messages.")
        return

    for r in rows:
        ts = _ts(r["time_created"])
        mtype = r["type"]
        text = _extract_text_from_data(r["data"])
        prefix = {"user": "👤", "assistant": "🤖", "system": "⚙", "idle": "�"}.get(mtype, "?")

        # Print with word-wrap
        wrapped = textwrap.fill(
            text,
            width=100,
            initial_indent=f"[{prefix} {ts}] ",
            subsequent_indent=" " * (len(ts) + 5),
        )
        print(wrapped)
        print()


def cmd_search(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    rows = conn.execute(
        """
        SELECT sm.session_id, sv.title, sv.slug, sm.seq, sm.type, sm.time_created, sm.data
        FROM session_message sm
        JOIN session_v2 sv ON sv.id = sm.session_id
        WHERE sm.data LIKE ?
        ORDER BY sm.time_created DESC
        LIMIT ?
        """,
        (f"%{args.query}%", args.limit),
    ).fetchall()

    if not rows:
        print(f"No matches for: {args.query}")
        return

    for r in rows:
        session_label = r["title"] or r["slug"] or r["session_id"]
        ts = _ts(r["time_created"])
        text = _extract_text_from_data(r["data"])
        match = _ellipsis(text)

        print(f"[{ts}] {r['type']:<9} [{session_label}]")
        print(f"  {match}")
        print()


# ── main ─────────────────────────────────────────────────────────────


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Query OpenCode session history from the local database.",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    # list
    p_list = sub.add_parser("list", help="List recent sessions")
    p_list.add_argument("--db", default=str(DEFAULT_DB), help="Path to opencode.db")
    p_list.add_argument("--limit", type=int, default=20)

    # show
    p_show = sub.add_parser("show", help="Show messages in a session")
    p_show.add_argument("session_id", help="Session ID (e.g. ses_...)")
    p_show.add_argument("--db", default=str(DEFAULT_DB), help="Path to opencode.db")
    p_show.add_argument("--limit", type=int, default=500)

    # search
    p_search = sub.add_parser("search", help="Search session messages")
    p_search.add_argument("query", help="Text to search for")
    p_search.add_argument("--db", default=str(DEFAULT_DB), help="Path to opencode.db")
    p_search.add_argument("--limit", type=int, default=50)

    args = parser.parse_args()
    conn = _open_db(args.db)

    try:
        {"list": cmd_list, "show": cmd_show, "search": cmd_search}[args.command](conn, args)
    finally:
        conn.close()


if __name__ == "__main__":
    main()