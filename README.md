<p align="center">
  <img src="docs/preview.svg" width="900" alt="Codex Menu in the macOS menu bar, showing 24% left in the five-hour window and 72% left for the week.">
</p>

<p align="center">
  <a href="https://github.com/shamil-developer/codex-menu/releases/latest"><img src="https://img.shields.io/github/v/release/shamil-developer/codex-menu?label=release&amp;color=7956CC&amp;labelColor=30254A" alt="Latest release"></a>
  <a href="#install-with-homebrew"><img src="https://img.shields.io/badge/macOS-13%2B-7956CC?logo=apple&amp;labelColor=30254A" alt="macOS 13 or later"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7956CC?labelColor=30254A" alt="MIT license"></a>
</p>

<a name="install-with-homebrew"></a>

## 🚀 Install with Homebrew

```sh
brew tap shamil-developer/codex-menu https://github.com/shamil-developer/codex-menu.git
brew install shamil-developer/codex-menu/codex-menu
codex-menu
```

## Usage

Sign in to the Codex desktop app or CLI. **Codex Menu** reads limits from the local `codex app-server` and shows the lowest remaining percentage in the menu bar.

| Menu bar | Details |
| --- | --- |
| `24% · 5 h` | You have 24% left in your five-hour window. |
| **Hover or click** | See all limits, reset times and available extra resets. |
| **Right-click** | Choose **Settings** or **Quit**. |
| **Settings** | Choose the Codex executable and set the refresh interval to 30 seconds, 1 minute (default) or 5 minutes. |
| **Settings → Proxy URL** | Enter an HTTP or HTTPS proxy URL without credentials and click **Apply**. Clear the field and click **Apply** to restore the default network settings. |

On first launch, Codex Menu adds itself to **Open at Login**. Remove it in **System Settings → General → Login Items & Extensions** and it stays off.

<details>
<summary><strong>Update or uninstall</strong></summary>

Quit Codex Menu before updating or uninstalling.

**Update**

```sh
brew update
brew upgrade codex-menu
codex-menu
```

**Uninstall**

```sh
brew uninstall codex-menu
brew untap shamil-developer/codex-menu
```

</details>

<details>
<summary><strong>Build from source</strong></summary>

Both [Homebrew](https://brew.sh/) and manual builds use the Xcode Command Line Tools with Swift 5.9 or later. To build manually, run these commands from the repository root.

```sh
make test
make run
```

`make build` creates a universal app at `dist/Codex Menu.app`.

</details>

---

[MIT](LICENSE) · [Releases](https://github.com/shamil-developer/codex-menu/releases) · [Homebrew formula](https://github.com/shamil-developer/codex-menu/blob/main/Formula/codex-menu.rb)

Codex Menu is an independent project unaffiliated with OpenAI.
