# Codex Menu

**See your OpenAI Codex usage limits and reset times in the macOS menu bar.** Codex Menu is a small, native app focused on Codex: no dashboard to open and no API key to configure.

macOS 13 or later · Apple Silicon and Intel · 8 interface languages

![Codex Menu interface illustration: a menu bar indicator and a card with weekly and five-hour limits](docs/preview.svg)

[![Download for macOS](docs/download-macos.svg)](https://github.com/shamil-developer/codex-menu/releases/latest/download/Codex-Menu.dmg)

One disk image for Apple Silicon and Intel. The app is not notarized. macOS may ask you to confirm the first launch.

## What it shows

- **Remaining usage.** The menu bar shows one percentage. If Codex reports two limits, it shows the one with the lower percentage remaining.
- **Reset times.** Hover over the indicator to see each limit and when it resets. If Codex reports extra resets, the card also shows their count and any expiry dates.
- **Connection status.** A green dot means the last request succeeded. A red dot means the app cannot read fresh data. Hover over the indicator to see the reason.
- **Eight languages.** English, Russian, Spanish, French, German, Portuguese, Japanese, and Simplified Chinese. The app follows your macOS language settings and uses English if no supported language matches.

## Run on your Mac

You need **macOS 13 or later**, on Apple Silicon or Intel. Install Codex for macOS or the Codex CLI, then sign in.

### Install the app

1. Download and open `Codex-Menu.dmg`.
2. Drag **Codex Menu** into **Applications**.
3. Open **Codex Menu** from Applications. The indicator appears in the menu bar, not in the Dock.

If macOS blocks the first launch, follow [Apple’s instructions for apps that are not notarized](https://support.apple.com/en-us/102445). After you try to open the app, go to **System Settings → Privacy & Security** and select **Open Anyway** if you trust the download.

### Build from source

1. Install Xcode Command Line Tools with Swift 5.9 or later. You do not need the full Xcode app.
2. Clone this repository.
3. Open Terminal in the project folder.
4. Run `make run`.

| Command | Result |
| --- | --- |
| `make run` | Build and open the app. |
| `make build` | Build the universal app at `dist/Codex Menu.app`. |
| `make test` | Run the unit tests with sample data. No Codex account is needed. |
| `make help` | List the available commands. |

The local build is signed ad hoc and is not notarized. macOS can block the first launch if you copy this build to another Mac.

## Settings and troubleshooting

Right-click the indicator and select **Settings**. The window shows the Codex executable and the check interval. Choose **30 seconds**, **1 minute** (the default), or **5 minutes**.

If Codex is not found, select **Choose File…**. For the CLI, run `command -v codex` in Terminal to find the file. The desktop app includes its executable at `Codex.app/Contents/Resources/codex`.

For diagnostics, open **Console** and filter for `dev.codexmenu.local`. macOS manages log retention. The app does not log credentials, account data, or response bodies.

## How it works

The app reads limits through the local Codex app server. It reads them at startup, when you open the card, and at the selected interval. It also listens for limit updates.

Codex Menu uses your existing Codex sign-in. It does not ask for an API key, start a model, or use a reset.

## License

[MIT](LICENSE). Codex Menu is unofficial and is not affiliated with OpenAI. The preview uses the Codex icon to identify the installed app. Codex and its icon belong to OpenAI. Codex Menu loads the icon locally and does not bundle it with the app.
