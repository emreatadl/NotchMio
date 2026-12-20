# Design notes: what we learned from existing notch apps

Before writing NotchMio we studied how existing notch apps work, mainly
[Sapphire](https://github.com/cshariq/Sapphire) (AGPL-3.0). We read its structure and README to learn
which techniques work on current macOS. **No code was copied.** NotchMio is MIT and was written independently.

## Observations

| Topic | Typical approach | NotchMio's choice |
|---|---|---|
| Codebase | Very large (Sapphire: ~650 Swift files, ~200k lines; single controllers of 3–4k lines) | Small and modular; logic in a tested core module |
| Now playing on macOS 15.4+ | `mediaremote-adapter` via `/usr/bin/perl` | The same, BSD-licensed adapter, plus an AppleScript fallback |
| Hover detection | Extra invisible "probe" windows | Mouse-moved event monitors, no extra windows |
| Telemetry | Firebase analytics in some apps | None |
| Bundled assets | Some apps ship copies of Apple system sounds and prebuilt dylibs | Only system sounds by name; third-party code built from pinned source |
| Spotify | Private web APIs (fragile, account-bound) | Control through MediaRemote / AppleScript only |
| Build | Xcode project with many targets | Swift Package and one shell script; CI on GitHub Actions |

## Where NotchMio means to do better

1. **Reliability over feature count.** Each feature is small, can be turned off, and asks for its permission late.
2. **Performance.** Event-driven where possible (Core Audio, IOKit, EventKit). The only polling is a cheap
   brightness read five times a second.
3. **Privacy.** No accounts, no analytics. Network use: Open-Meteo, plus album-art URLs in the AppleScript fallback.
4. **Contributor-friendly.** Builds with `make run`, and the core is unit-tested on Linux and macOS.
