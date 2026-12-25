# Contributing to NotchBar

Thanks for your interest in contributing to **NotchBar**!

## Design Principles

NotchBar intentionally stays minimal, native, and trustworthy. Please keep these constraints in mind when proposing changes:

- **Zero third-party dependencies**: Pure Swift + Apple system frameworks (`AppKit`, `Carbon`, `CoreGraphics`, `ApplicationServices`, `ServiceManagement`).
- **No Screen Recording permission**: Read status bar metadata on demand via `CGWindowListCopyWindowInfo`.
- **No background polling or global mouse hooks**: Scan only when the user opens the menu.
- **No persistent settings window**: Keep everything inside a clean native `NSMenu`.
- **Safe defaults**: Never warp the user's cursor, never force-quit apps, and never clobber third-party spacing preferences.

## Development Workflow

Requires macOS 14.0+ SDK and Swift 5.9+.

```bash
# Run unit tests
make test

# Build native .app bundle into dist/NotchBar.app
make app

# Build Universal Binary (arm64 + x86_64)
make universal

# Package DMG, ZIP, and SHA-256 checksums
make release
```

## Localization

User-facing strings live in:

- `Sources/NotchBarCore/Localization.swift`
- `Resources/en.lproj/Localizable.strings`
- `Resources/zh-Hans.lproj/Localizable.strings`

`LocalizationTests` automatically verifies that all three stay strictly in sync. When adding or editing any string, update all three files and run `make test`.

## Pull Requests

1. Add or update unit tests in `Tests/NotchBarTests/` for behavioral changes.
2. Make sure `make test` and `make app` pass cleanly without warnings.
3. Keep PRs focused and concise, explaining the scenario or macOS edge case addressed.
