#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$HOME/Applications/CodexBar.app"
SUPPORT="$HOME/Library/Application Support/CodexBar"
HOOKS="$HOME/.codex/hooks.json"
VERSION="$(cat "$ROOT/VERSION")"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "CodexBar needs macOS."
  exit 1
fi

mkdir -p "$HOME/Applications" "$SUPPORT" "$HOME/.codex"
swift build -c release --package-path "$ROOT"

# Check the existing Codex configuration before replacing the app bundle.
python3 - "$HOOKS" <<'PY'
import json
import pathlib
import sys
path = pathlib.Path(sys.argv[1])
if path.exists():
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except Exception as error:
        raise SystemExit(f"Could not parse {path}: {error}; file left unchanged")
    if not isinstance(data, dict):
        raise SystemExit(f"Expected a JSON object in {path}; file left unchanged")
PY

pkill -x CodexBar 2>/dev/null || true
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROOT/.build/release/CodexBar" "$APP/Contents/MacOS/CodexBar"
cp -R "$ROOT/Resources/Mascot" "$APP/Contents/Resources/Mascot"

cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>CodexBar</string>
<key>CFBundleIdentifier</key><string>dev.codexbar.app</string>
<key>CFBundleName</key><string>CodexBar</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
cp "$ROOT/hooks/relay.py" "$SUPPORT/relay.py"
chmod 700 "$SUPPORT/relay.py"

if [[ -f "$HOOKS" ]]; then
  cp "$HOOKS" "$HOOKS.codexbar-backup-$(date +%Y%m%d%H%M%S)"
fi
python3 - "$HOOKS" "$SUPPORT/relay.py" <<'PY'
import json
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
relay = sys.argv[2]
try:
    data = json.loads(path.read_text(encoding="utf-8"))
except FileNotFoundError:
    data = {}
except Exception as error:
    raise SystemExit(f"Could not parse {path}: {error}; file left unchanged")

hooks = data.setdefault("hooks", {})
for event in ("SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PermissionRequest", "Stop", "SessionEnd"):
    entries = hooks.setdefault(event, [])
    if any("Application Support/CodexBar/relay.py" in json.dumps(item) for item in entries):
        continue
    timeout = 60 if event == "PermissionRequest" else 3
    entries.append({"hooks": [{"type": "command", "command": f"/usr/bin/python3 '{relay}'", "timeout": timeout}]})

path.parent.mkdir(parents=True, exist_ok=True)
path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY

open "$APP"
echo "Installed CodexBar. In Codex, open /hooks and review/trust the new hooks."
