# Contributing to NotchMio

Thanks for helping!

## Ground rules

- **Write your own code.** Do not paste code from other notch apps. Many of them are GPL or AGPL,
  which cannot be combined with NotchMio's MIT license. Ideas are fine, code is not.
- **No analytics or tracking**, and no network calls except those a feature visibly needs.
- **Every feature can be switched off** in Settings.
- **Ask for permissions late:** only when the user turns on the feature that needs them.

## Layout

- `Sources/NotchMioCore`: platform-independent logic (parsing, layout, state machines). Put anything
  testable here, with tests in `Tests/NotchMioCoreTests`. It builds on Linux too.
- `Sources/NotchMio`: the macOS app (AppKit + SwiftUI).

## Before opening a PR

```sh
swift test
scripts/build-app.sh
```

Then test the change on a Mac with a notch if you can, and on one without.

The optional GitHub Actions workflow is stored in `docs/build.yml.example`. To enable it, copy it to `.github/workflows/build.yml` with workflow write permission.
