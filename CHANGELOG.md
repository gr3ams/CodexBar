# Changelog

## 2.1.0 · Usage at a glance

- Replaced the empty indicators with the percentage **remaining** in the five-hour and weekly Codex windows.
- Added **Rings** and **Bars** buttons at the right edge of the app. CodexBar remembers your selection across launches.
- Started checking recent local Codex session logs every 10 seconds. A dash marks a missing or expired reading.
- Reformatted model IDs such as `gpt-6.3-astra` as **GPT-6.3 Astra**.

## 2.0.0 · Animated mascot

- Added a larger pixel robot with five animations for idle, thinking, typing, completion, and warnings.
- Made **Done** return to **Ready** after 20 seconds. The countdown survives an app restart.
- Bundled the app icon and all 30 animation frames so the installer works without the original illustrations.
- Moved installation to `./install.sh` in the project root and added a check for malformed hook configuration before replacing the app.

## 1.0.0 · First Touch Bar build

- Displayed Codex activity, project, model, and elapsed time alongside a pixel mascot.
- Added **Allow** and **Deny** for permission requests, with a 55-second timeout.
- Added menu bar controls to show or hide the Touch Bar and scripts to install and remove Codex hooks.
