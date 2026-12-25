# Changelog

All notable changes to NotchBar will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.1.0] - 2026-12-25

### Added
- Native English (`en`) and Simplified Chinese (`zh-Hans`) localization (`Localizable.strings` + runtime fallback) following system language preferences automatically.
- Universal Binary (`arm64` + `x86_64`) build support (`Scripts/build_app.sh --universal` and `make universal`).
- Release packaging script (`Scripts/package_release.sh` and `make release`) producing compressed `.dmg`, `.zip`, and `SHA256SUMS.txt`.
- GitHub Actions CI (`ci.yml`) and automated tag-based Release workflow (`release.yml`).
- Centralized `AppIdentity` metadata, helpful item tooltips, and version info tooltip on Quit.
- Expanded unit test suite (32 tests) covering display edge hit-testing, transitive off-screen adjacency chaining, advertised AX action selection, hotkey popup clamping, and localization key synchronization.

### Improved
- Refined macOS app icon rendering in `Scripts/generate_icon.swift` with elevation shadows, gradient tiles, and `--png` export support.
- `ScreenNotchGeometry.menuScreen()` now cleanly handles cursors resting against the very top or outer edges of a display.
- `NotchDetector.snapshot()` now detects multi-item consecutive off-screen chains next to visible status items without admitting unrelated off-screen windows.
- `AppTrigger` now checks advertised Accessibility actions (`AXActionNames`) before dispatching `AXPress` / `AXShowMenu`, reducing delays for apps that only expose `AXShowMenu`.
- Hotkey menu popup positioning (`⌥⌘B`) now uses display intersection and safe horizontal clamping across narrow or multi-monitor layouts.
- Bounded one-shot icon relocation per display layout change to avoid repeated status item recreation.

## [2.0.1] - 2026-12-25

### Added
- Initial pure-AppKit macOS 14+ release with zero third-party dependencies.
- On-demand notch occlusion detection via WindowServer metadata without Screen Recording permission or background polling.
- Safe "Open Window" fallback for regular apps parked at borderline notch coordinates.
- Accessibility-powered menu activation, Option-to-quit (disabled for hotkey sessions), safe global compact menu bar spacing with external-change preservation, and native `SMAppService` Launch at Login.
