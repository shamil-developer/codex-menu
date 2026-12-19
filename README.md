<h1 align="center">
  <img src="Resources/AppIcon.svg" width="88" height="88" alt="">
  <br>
  Codex Menu
</h1>

<p align="center">See your remaining Codex usage and reset times in the macOS menu bar.</p>

<p align="center">
  <a href="https://github.com/shamil-developer/codex-menu/releases/latest"><img src="https://img.shields.io/github/v/release/shamil-developer/codex-menu?label=release&amp;color=7352C4&amp;labelColor=382D53" alt="Latest Codex Menu release"></a>
  <a href="#installation"><img src="https://img.shields.io/badge/macOS-13%2B-7352C4?logo=apple&amp;logoColor=white&amp;labelColor=382D53" alt="macOS 13 or later"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7352C4?labelColor=382D53" alt="MIT license"></a>
</p>

<p align="center">
  <img src="docs/preview.svg" width="760" alt="The menu bar shows 24% left for five hours. The card also shows 72% left for the week and both reset times.">
</p>

## Installation

Requires macOS 13 or later on Apple silicon or Intel, [Homebrew](https://brew.sh/) and up-to-date Xcode Command Line Tools.

### Install with Homebrew

This repository also serves as the Homebrew tap. Homebrew builds Codex Menu on your Mac.

```sh
brew tap shamil-developer/codex-menu https://github.com/shamil-developer/codex-menu.git
brew install shamil-developer/codex-menu/codex-menu && codex-menu --setup-login
```

The setup command adds Codex Menu to **Open at Login** once and exits. If you skip it, the first launch handles setup. To turn it off, remove Codex Menu in **System Settings → General → Login Items & Extensions**. The app respects that choice across updates.

### Launch now

Sign in to the Codex desktop app or CLI. To start Codex Menu before your next login, run this in Terminal.

```sh
codex-menu
```

Hover over the robot in the menu bar to see your limits. Right-click for **Settings** or **Quit**. Quitting keeps the app closed for the rest of your session unless you reopen it.

[Update](#update) · [Uninstall](#uninstall) · [Moving from the old tap](#moving-from-the-old-tap) · [Formula](https://github.com/shamil-developer/codex-menu/blob/main/Formula/codex-menu.rb)

## Features

📊 **Remaining usage** — The menu bar shows the lowest percentage left across your limits.

🕒 **Reset times** — See when each limit resets, how many extra resets you have and when they expire.

🟢 **Connection status** — Green means the last check succeeded. Hover over a red dot to see the error.

🌐 **Eight languages** — Codex Menu follows your macOS language settings, with English as the fallback.

<details>
<summary>Supported languages</summary>

English, Russian, Spanish, French, German, Portuguese, Japanese and Simplified Chinese.

</details>

## Settings and troubleshooting

Right-click the robot and choose **Settings**.

| Setting | Options |
| --- | --- |
| **Check every** | 30 seconds, 1 minute (default) or 5 minutes. |
| **Path to Codex** | Select **Choose File…** to locate the Codex executable manually. |

<details>
<summary><strong>Codex Menu can’t find Codex or read my limits</strong></summary>

Check that you’re signed in to Codex. If you need to set the path manually, use the executable for your installation.

- **Desktop app** — `/Applications/Codex.app/Contents/Resources/codex`
- **CLI** — Run `command -v codex` in Terminal to find the path.

For diagnostics, open **Console** and filter for `dev.codexmenu.local`. macOS manages log retention. Codex Menu does not log credentials, account data or response bodies.

</details>

## Update

Quit Codex Menu, then update and reopen it.

```sh
brew update
brew upgrade codex-menu
codex-menu
```

## Uninstall

Quit Codex Menu and remove it from **Open at Login** if it’s listed. Then run the following commands.

```sh
brew uninstall codex-menu
brew untap shamil-developer/codex-menu
```

## Moving from the old tap

If you installed from `shamil-developer/tap`, quit Codex Menu and run this once. Your settings stay in place.

```sh
HOMEBREW_NO_AUTO_UPDATE=1 brew tap shamil-developer/codex-menu https://github.com/shamil-developer/codex-menu.git
HOMEBREW_NO_AUTO_UPDATE=1 brew reinstall shamil-developer/codex-menu/codex-menu && codex-menu --setup-login
brew untap shamil-developer/tap
```

## How it works

Codex Menu reads limits from the local Codex app server at launch, when you open the card and at your chosen interval. It also listens for limit updates.

The app uses your existing Codex sign-in. You don’t need an API key. Checking limits doesn’t start a model or use a reset.

<details>
<summary><strong>Build from source</strong></summary>

Install the Xcode Command Line Tools with Swift 5.9 or later. The standalone tools include everything needed to build the app.

```sh
git clone https://github.com/shamil-developer/codex-menu.git
cd codex-menu
make run
```

| Command | Result |
| --- | --- |
| `make run` | Build and open the app. |
| `make build` | Build the universal app at `dist/Codex Menu.app`. |
| `make test` | Run the unit tests with sample data. No Codex account is needed. |
| `make help` | List the available commands. |

</details>

## License

[MIT](LICENSE). Codex Menu is unofficial and is not affiliated with OpenAI. The preview uses the Codex icon to identify the installed app. Codex and its icon belong to OpenAI. Codex Menu loads the icon locally and does not bundle it with the app.
