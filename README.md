<div align="center">
  <img src="Resources/AppIcon.png" width="160" alt="CodexBar app icon">
  <h1>CodexBar</h1>
  <p><strong>A Touch Bar companion for Codex CLI</strong></p>
  <p>Follow a task, check your remaining usage, and answer permission requests from your keyboard.</p>
  <p><a href="#install">Install</a> · <a href="#on-the-touch-bar">Controls</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="LICENSE">MIT license</a></p>
</div>

![CodexBar 2.1 on a MacBook Pro Touch Bar showing Ready, 85% left for five hours, 97% left for the week, GPT-6.3 Astra, and the Rings and Bars buttons](screenshot1.png)

## Install

You'll need a **MacBook Pro with a Touch Bar**, macOS 12 or later, Codex CLI with hooks enabled, Python 3, and the Swift compiler from Xcode or the Xcode Command Line Tools.

Open Terminal in the extracted CodexBar folder and run the installer.

```sh
./install.sh
```

The installer builds the app in `~/Applications`, backs up any existing `~/.codex/hooks.json`, adds the CodexBar hooks, and launches the app.

1. Restart Codex CLI to load the hooks.
2. Open `/hooks` in Codex and review and trust the CodexBar entries.
3. Send a prompt and watch the mascot switch from **Ready** to **Thinking**.

Use **CodexBar → Show Touch Bar** in the macOS menu bar to bring it back after hiding it.

## On the Touch Bar

| Control | What you'll see |
| --- | --- |
| **Activity** | The mascot follows the task from thinking to typing. The status shows the current action, project, and elapsed time. **Done** returns to **Ready** after 20 seconds. |
| **5H** and **7D** | The percentage left in each window. A fuller ring or longer bar means more usage available. |
| **Rings** and **Bars** | Tap either button on the right to change both indicators. CodexBar remembers your choice. |
| **Model** | A readable model name such as **GPT-6.3 Astra**. The token total is still a placeholder. |
| **Allow** and **Deny** | Respond to a pending permission request. After 55 seconds without a tap, Codex handles the prompt as usual. |

**Seeing a dash under 5H or 7D?** CodexBar checks local session logs about every 10 seconds. A dash means the latest reading expired or CodexBar couldn't find one for that window. New percentages appear when Codex records another reading.

## Under the hood

<details>
<summary><strong>Privacy and local files</strong></summary>

CodexBar runs locally. The app scans the ends of recent session logs in `~/.codex/sessions` or the configured Codex home for usage events. It keeps quota values in memory.

The hook relay saves status, short details such as a filename, tool and project names, model, timing, and pending permission requests in `~/Library/Application Support/CodexBar`. It makes no network requests and stores no prompts, full commands, file contents, or conversation transcripts.

</details>

<details>
<summary><strong>Compatibility and artwork</strong></summary>

The installer builds from source. CodexBar uses private AppKit methods to show the Touch Bar across apps, so compatibility can change with macOS updates.

The app icon and animation frames live in `Resources/`. To regenerate the frames, restore the original illustrations to `icons/`, install Pillow, and run `python3 scripts/generate-mascot-frames.py` from the app's source folder.

</details>

## Uninstall

Run this from the same directory you used for installation.

```sh
./scripts/uninstall.sh
```

The uninstaller backs up the hooks file, removes the CodexBar entries, and deletes the app and its local state. It keeps the backup.

---

Inspired by [Clawdbar](https://github.com/theDeviser/clawdbar). CodexBar is an independent project unaffiliated with OpenAI or Apple. [MIT license](LICENSE)
