#!/usr/bin/env python3
"""Minimal Codex hook relay. Prompt text and command bodies are never stored."""
import json
import os
import pathlib
import sys
import time
import uuid

ROOT = pathlib.Path(os.environ.get("CODEXBAR_HOME", str(pathlib.Path.home() / "Library/Application Support/CodexBar")))
REQUESTS = ROOT / "requests"
RESPONSES = ROOT / "responses"
STATE = ROOT / "state.json"


def atomic_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    os.chmod(path.parent, 0o700)
    temp = path.with_name("." + path.name + ".tmp")
    temp.write_text(json.dumps(value, separators=(",", ":")), encoding="utf-8")
    os.chmod(temp, 0o600)
    os.replace(temp, path)


def main():
    try:
        event = json.load(sys.stdin)
    except Exception:
        return 0

    name = str(event.get("hook_event_name", ""))
    tool = str(event.get("tool_name", ""))[:32]
    cwd = event.get("cwd")
    project = pathlib.Path(cwd).name[:32] if isinstance(cwd, str) and cwd else None
    model = str(event.get("model", ""))[:32] or None

    status, detail = "Working", "Codex is working"
    if name in ("SessionStart", "UserPromptSubmit"):
        status, detail = "Thinking", "Codex is thinking"
    elif name == "PreToolUse":
        labels = {"Bash": "Running command", "exec_command": "Running command",
                  "apply_patch": "Editing", "read_file": "Reading",
                  "grep_files": "Searching", "glob_file_search": "Finding files"}
        status = labels.get(tool, "Using " + (tool or "tool"))
        tool_input = event.get("tool_input")
        candidate = tool_input.get("file_path") or tool_input.get("path") if isinstance(tool_input, dict) else None
        detail = pathlib.Path(candidate).name[:48] if isinstance(candidate, str) and candidate else "Codex is working"
    elif name == "PostToolUse":
        status, detail = "Working", "Step complete"
    elif name == "Stop":
        status, detail = "Done", "Your turn"
    elif name == "SessionEnd":
        status, detail = "Ready", "Codex is ready"
    elif name == "PermissionRequest":
        status, detail = "Needs your call", "Permission request"

    previous = {}
    try:
        previous = json.loads(STATE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        pass
    started_at = time.time() if name in ("SessionStart", "UserPromptSubmit") else previous.get("started_at")
    if status in ("Done", "Ready"):
        started_at = None
    finished_at = time.time() if name == "Stop" else None
    state = {"status": status, "detail": detail, "project": project,
             "model": model, "started_at": started_at, "finished_at": finished_at}
    atomic_json(STATE, state)

    if name != "PermissionRequest":
        return 0

    request_id = uuid.uuid4().hex
    request_file = REQUESTS / (request_id + ".json")
    response_file = RESPONSES / (request_id + ".json")
    atomic_json(request_file, {"id": request_id, "tool": tool or "Tool", "project": project})

    # If no one taps within 55 seconds, produce no decision so Codex shows its
    # regular approval prompt. The hook itself never auto-approves on timeout.
    deadline = time.monotonic() + 55
    try:
        while time.monotonic() < deadline:
            try:
                choice = json.loads(response_file.read_text(encoding="utf-8")).get("decision")
            except (OSError, ValueError):
                time.sleep(0.25)
                continue
            if choice == "allow":
                print(json.dumps({"hookSpecificOutput": {"hookEventName": "PermissionRequest",
                      "decision": {"behavior": "allow"}}}))
            elif choice == "deny":
                print(json.dumps({"hookSpecificOutput": {"hookEventName": "PermissionRequest",
                      "decision": {"behavior": "deny", "message": "Denied from CodexBar."}}}))
            atomic_json(STATE, {**state, "status": "Working", "detail": "Approval handled"})
            return 0
    finally:
        for path in (request_file, response_file):
            try:
                path.unlink()
            except OSError:
                pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
