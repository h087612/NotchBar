<p align="center">
  <img src="assets/app-icon.png" width="112" height="112" alt="NotchBar App Icon" />
</p>

<h1 align="center">NotchBar</h1>

<p align="center">
  <strong>Access menu bar apps hidden behind the MacBook notch — in a pure AppKit binary with zero dependencies.</strong>
</p>

<p align="center">
  <a href="https://github.com/h087612/NotchBar/actions/workflows/ci.yml"><img src="https://github.com/h087612/NotchBar/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/h087612/NotchBar/releases/latest"><img src="https://img.shields.io/github/v/release/h087612/NotchBar?color=2b7de9&label=Release" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white" alt="macOS 14.0+" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/Dependencies-0-16a34a" alt="Zero Dependencies" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="MIT License" /></a>
</p>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="assets/hero-banner.jpg" width="100%" alt="NotchBar revealing menu bar apps hidden behind the MacBook notch" />
</p>

---

## Why NotchBar?

Many macOS menu bar managers request **Screen Recording** permission, run background polling timers, inject global mouse hooks, or ship heavy SwiftUI/Electron preferences panels.

**NotchBar** takes the opposite approach:

- **Single status bar icon, native `NSMenu`** — blends straight into macOS with zero persistent windows.
- **Zero third-party dependencies** — pure Swift + Apple system frameworks (`AppKit`, `Carbon`, `CoreGraphics`, `ApplicationServices`, `ServiceManagement`).
- **On-demand inspection only** — reads WindowServer metadata *only when you open the menu*. No background polling, no screen capture, no global mouse listeners.
- **Safety-first interaction** — never warps your cursor, never sends blind clicks to hidden coordinates, never force-quits apps, and never clobbers spacing preferences modified by other tools.
- **Bilingual out of the box** — automatically follows your macOS language in **English** and **Simplified Chinese**.

## Features

- **Notch Occlusion Detection**: Lists status items hidden behind the physical camera notch (or pushed off-screen next to visible items) at the top of the menu, while tucking visible items into **Other Menu Bar Apps**.
- **Smart Borderline Handling**: Regular apps such as WeChat sometimes park just outside the right edge of the notch with ambiguous visibility metadata. NotchBar labels them **Open Window** and activates the app safely instead of dispatching mouse events to unconfirmed coordinates.
- **Direct Status Menu Activation**: With optional **Accessibility** access, NotchBar queries advertised Accessibility actions (`AXPress` / `AXShowMenu`) off the main thread with bounded timeouts to open another app's status menu directly. Without Accessibility access, regular apps still reopen their windows cleanly.
- **Safe Option-to-Quit**: Hold `⌥` while browsing a mouse-opened menu to gracefully request an app to quit (never force-quit; protected system apps and unconfirmed entries are excluded). When opened via `⌥⌘B`, quit actions are intentionally hidden so holding `⌥` never causes accidental quits.
- **Global Compact Menu Bar Spacing**: Toggle compact `NSStatusItemSpacing` / `NSStatusItemSelectionPadding` (`6` / `6`) for the current user. NotchBar backs up your previous values before changing them, restores them cleanly on disable, and preserves any manual changes made later by other tools.
- **Native Launch at Login**: Uses Apple's `SMAppService.mainApp` login item API with clear approval status prompts.
- **Multi-Monitor & Edge Aware**: Correctly handles offset displays, vertical arrangements, top/outer display edge cursor positions, and clamped hotkey popup positioning.

## Installation

### Option 1: Download Prebuilt Release (Universal — Apple Silicon & Intel)

1. Download the latest `NotchBar-<version>-universal.dmg` (or `.zip`) from [**GitHub Releases**](https://github.com/h087612/NotchBar/releases/latest).
2. Drag `NotchBar.app` into `/Applications`.
3. **First launch (ad-hoc signed build)**: Because NotchBar is an open-source ad-hoc signed build rather than notarized with a paid Apple Developer ID, macOS Gatekeeper may quarantine the downloaded bundle. Run:

```bash
xattr -dr com.apple.quarantine /Applications/NotchBar.app
open /Applications/NotchBar.app
```

> If you are upgrading from a previous version, quit the running instance from its menu before opening the new build, and re-approve Accessibility access in **System Settings → Privacy & Security → Accessibility** if macOS prompts.

### Option 2: Build from Source

Requires **macOS 14.0+** SDK and **Swift 5.9+**.

```bash
git clone https://github.com/h087612/NotchBar.git
cd NotchBar

# Run unit tests
make test

# Build native .app into dist/NotchBar.app
make app
open dist/NotchBar.app
```

Optional commands:

```bash
# Install atomically into /Applications (verifies bundle ID & code signature first)
make install

# Or install into ~/Applications
make install INSTALL_DIR="$HOME/Applications"

# Build Universal Binary (arm64 + x86_64) and package DMG + ZIP + SHA256SUMS
make release
```

## Usage & Shortcuts

| Action | Behavior |
| :--- | :--- |
| **Click NotchBar icon** | Inspects the current display's menu bar on demand and lists hidden items first |
| **`⌥⌘B`** | Opens NotchBar's menu on the active display (Option-to-quit is hidden for safety) |
| **`⌘` + drag icon** | Recommended: drag NotchBar right next to Control Center so it stays visible |
| **Hold `⌥` in mouse menu** | Switches eligible app rows to **Quit \<App\>** (graceful terminate only) |

## Permissions & Privacy

| Permission | Required? | Purpose |
| :--- | :---: | :--- |
| **Screen Recording** | **Never** | NotchBar never captures screen pixels or window images. |
| **Accessibility** | Optional | Lets NotchBar invoke `AXPress` / `AXShowMenu` on other apps' status bar items (essential for menu-bar-only apps). |
| **Login Items** | Optional | Only used if you toggle **Launch at Login**. |

## Architecture & Testing

```text
Sources/
├── NotchBar/main.swift                 # Minimal entry point
└── NotchBarCore/
    ├── AppIdentity.swift               # Centralized bundle identity & version metadata
    ├── Localization.swift              # EN / zh-Hans localization with bundle & fallback lookup
    ├── NotchDetector.swift             # Screen geometry, CGWindow filtering & adjacency chains
    ├── AppTrigger.swift                # Off-main-thread AX trigger, safe click & window fallback
    ├── MenuBarSpacing.swift            # Atomic global spacing backup, restore & rollback
    └── StatusBarController.swift       # Native NSMenu, global hotkey & SMAppService control
Resources/
├── en.lproj/Localizable.strings
└── zh-Hans.lproj/Localizable.strings
Tests/NotchBarTests/                    # 32 unit tests (zero host-preference mutation)
```

Unit tests cover notch boundary math, missing `kCGWindowIsOnscreen` flags, multi-monitor global coordinates, display-edge cursor hit tests, transitive hidden-item adjacency chains, stale window/PID rejection, advertised AX action selection, in-memory spacing rollback/external-change preservation, hotkey popup clamping, and strict `en`/`zh-Hans` localization synchronization.

## FAQ

<details>
<summary><strong>Why does an app say "Open Window" instead of opening its menu bar popover?</strong></summary>

Some regular applications (such as WeChat) report status item coordinates right at the edge of the notch with missing or off-screen window flags. Rather than risking a misdirected synthetic click, NotchBar marks them as **Open Window** and safely activates the app directly.
</details>

<details>
<summary><strong>Compact Menu Bar Spacing didn't immediately resize every icon?</strong></summary>

macOS caches `NSStatusItemSpacing` and `NSStatusItemSelectionPadding` per running app. Newly launched apps pick up the change right away; already-running apps update after they are relaunched or after you log out and back in. NotchBar deliberately avoids force-restarting Control Center.
</details>

<details>
<summary><strong>Why is "Compact Spacing" disabled with "(External Setting)"?</strong></summary>

If your Mac already had `6` / `6` configured before NotchBar ever saved a backup, NotchBar refuses to guess or overwrite your existing external configuration and shows the status read-only.
</details>

## License

MIT License — see [LICENSE](LICENSE) for details.
