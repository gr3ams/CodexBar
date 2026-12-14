# CodexBar

Codex on the MacBook Pro Touch Bar: live activity, approval buttons, a pixel
mascot, elapsed time, model and usage widgets.

This is an early native macOS build inspired by Clawdbar's layout. It uses
Codex lifecycle hooks and keeps event data local. The first build has honest
placeholders for plan limits and token totals until a supported Codex usage
source is connected. Dictation, preference controls, and full cutscenes are
follow-up work.

## Requirements

- MacBook Pro with a Touch Bar
- macOS 12 or later
- Swift 5.9+ and Python 3
- Codex CLI with hooks enabled

## Install from source

```sh
./scripts/install.sh
```

The installer builds `CodexBar.app`, copies the relay into Application Support,
and adds hook entries to `~/.codex/hooks.json`. It saves a timestamped backup
first. After installation, open `/hooks` in Codex and review/trust the new
hooks. Restart Codex CLI after installing so it discovers `~/.codex/hooks.json`.
If nobody taps Allow or Deny within 55 seconds, Codex continues with its normal
approval prompt.

## Privacy

The relay reads Codex hook JSON from stdin, but only stores the event status,
tool name, project folder name, and model. It never writes prompts, full
commands, file contents, or transcripts. All app state is under
`~/Library/Application Support/CodexBar` and is removed by the uninstall
script.

The Touch Bar presenter uses private AppKit selectors, as Clawdbar does. Apple
may change them in a future macOS release. CodexBar is an independent project
and is not endorsed by OpenAI.

## Uninstall

```sh
./scripts/uninstall.sh
```

The uninstall script backs up `~/.codex/hooks.json` before removing only the
CodexBar hook entries.
