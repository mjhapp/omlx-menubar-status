# Contributing

Thanks for your interest in improving OMLX Menubar Status!

## Ground rules

- **One concern per PR.** Feature, fix, or refactor — pick one; drive-by
  refactors belong in their own PR.
- **Keep CI green.** Every PR runs the test suite on macOS
  (`Build & test`). "Done" means builds and tests pass.
- **No secrets, keys, or personal data** in code, logs, or test
  fixtures. The app stores server URLs and API keys locally (API keys in
  the Keychain); never add telemetry or analytics.
- **Follow the codebase conventions:**
  - Swift 6 strict concurrency; async/await, no new completion handlers.
  - Sendable value types. No `!`, `try!`, `as!`, or `print` (use
    `Logger`).
  - Views hold no logic; inject dependencies through init and protocols;
    no singletons.
  - Keep DTOs, domain models, and display models separate.
  - Follow the HIG: SF Symbols, Dynamic Type, VoiceOver labels, Reduce
    Motion, AA contrast. Use leading/trailing, never left/right.
  - Swift Testing for services and view models, with protocol mocks;
    previews for every screen.

## Development setup

```sh
brew install xcodegen
xcodegen generate
open OMLXMenubarStatus.xcodeproj
```

Run the `OMLXMenubarStatus` scheme, or from the command line:

```sh
xcodebuild test -project OMLXMenubarStatus.xcodeproj \
  -scheme OMLXMenubarStatus -destination 'platform=macOS,arch=arm64'
```

Local builds are unsigned (ad-hoc), so macOS will prompt for Keychain
access on each build — that is expected. Regenerate the Xcode project
with `xcodegen generate` after adding or removing files.

## Pull requests

- Open the PR against `master` with a short, descriptive title.
- Fill in the PR template. Changes to `.github/**`, `project.yml`, or the
  entitlements file touch release, signing, or CI paths and require
  maintainer review by design — call them out in your PR description.
- Expect a review. Signing- or update-related changes will get extra
  scrutiny; that is normal, not a reflection on your work.

By submitting a contribution you agree that it is provided under the
[Apache License 2.0](LICENSE) that covers this repository.

## Reporting bugs

Open an issue with the bug report form. For security issues, see
[SECURITY.md](SECURITY.md) — do not file those publicly.
