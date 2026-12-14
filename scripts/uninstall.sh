#!/bin/bash
set -euo pipefail

APP="$HOME/Applications/CodexBar.app"
SUPPORT="$HOME/Library/Application Support/CodexBar"
HOOKS="$HOME/.codex/hooks.json"

if [[ -f "$HOOKS" ]]; then
  cp "$HOOKS" "$HOOKS.codexbar-backup-$(date +%Y%m%d%H%M%S)"
  python3 - "$HOOKS" <<'PY'
import json
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
data = json.loads(path.read_text(encoding="utf-8"))
hooks = data.get("hooks", {})
for event, entries in list(hooks.items()):
    remaining = [entry for entry in entries if "Application Support/CodexBar/relay.py" not in json.dumps(entry)]
    if remaining:
        hooks[event] = remaining
    else:
        hooks.pop(event, None)
if not hooks:
    data.pop("hooks", None)
path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY
fi
rm -rf "$APP" "$SUPPORT"
echo "Removed CodexBar and its hook entries. Backups of hooks.json were kept."
