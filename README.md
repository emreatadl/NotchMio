# NotchMio

[Website](https://emreatadl.github.io/NotchMio/) · [Watch the film](https://emreatadl.github.io/NotchMio/#film) · [Releases](https://github.com/emreatadl/NotchMio/releases)

**A fast, open-source home for your MacBook's notch.** NotchMio turns the notch into a live island:
what's playing, volume and brightness changes, charging, your next meeting, the weather, a timer.
Hover over it to open it.

> Status: **v0.1, early**. Feedback and pull requests are welcome.

## Features

| | |
|---|---|
| **Now Playing** | Album art and a visualizer around the notch; open it for controls and a seekable progress bar. Works with every player that reports to Control Center (Spotify, Music, Safari, Chrome, Podcasts, VLC, IINA...), including macOS 15.4 and later. |
| **HUDs** | Volume, display brightness, charger plugged in, low battery. |
| **Calendar** | Your next events, and a reminder in the notch a few minutes before each one. |
| **Weather** | Current conditions and today's high and low, for your location or a city you choose. No API key needed. |
| **Timer** | One click for 1–60 minutes. The countdown stays next to the notch while it runs. |
| **Keep Awake** | Prevent sleep forever or for 15 min / 1 h / 2 h. |

Also: works on Macs without a notch (hover at the top center of the screen), every display or just one, launch at login.

## Requirements

- macOS 14 Sonoma or later
- To build: Xcode 15.3+ (or the Swift 5.10+ toolchain) and `cmake` (`brew install cmake`)

## Apple Silicon test build

Download `NotchMio-arm64.dmg` from [Releases](https://github.com/emreatadl/NotchMio/releases), open the disk image, drag NotchMio.app onto Applications, then launch from Applications. The NotchMio app in v0.1.4 is Developer ID signed and notarized by Apple. Older beta releases were ad-hoc signed. Quit older Islandify builds before launching. Calendar and location permissions may be requested again.

The panel stays hidden by default. Move your pointer to the top center of the screen to reveal it. Choose **Settings → General → Island** for On hover, Always visible (including full screen) or Menu bar only (follows the visibility of the macOS menu bar).

## Build and run

```sh
# From a local clone of this repository, run:

make run          # builds build/NotchMio.app and opens it
```

Other targets:

```sh
scripts/build-dmg.sh              # build a drag-and-drop disk image with Python 3
make test                         # unit tests (also run on Linux)
UNIVERSAL=1 scripts/build-app.sh  # arm64 + x86_64
SKIP_ADAPTER=1 scripts/build-app.sh   # no cmake needed; now playing then supports Spotify and Music only
```

During development you can also run `swift run NotchMio`. Now playing then falls back to AppleScript,
because the adapter is only bundled into the `.app`.

### Permissions

NotchMio asks for what it needs only when a feature needs it:

| Permission | Used for |
|---|---|
| Calendars | Upcoming events |
| Location | Local weather (skip it by entering a city in Settings) |
| Automation (Spotify / Music) | Only in the AppleScript fallback |

Local ad-hoc signed builds get a new signature every time they are rebuilt, so macOS may ask again after a rebuild.

## How it works

- **The notch** is a borderless, non-activating `NSPanel` above the menu bar on every Space. It lets clicks
  through until you hover over it. Mouse-moved monitors handle the hover, so no Accessibility permission is needed.
- **Now playing** uses [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter). Since macOS 15.4
  only entitled processes can read MediaRemote, so the adapter runs inside the system's `/usr/bin/perl` and
  streams JSON. If it is missing or fails, NotchMio asks Spotify and Music through AppleScript instead.
- **Volume** comes from Core Audio property listeners, **battery** from IOKit power-source notifications,
  **brightness** from DisplayServices, sampled lightly. **Calendar** uses EventKit and **weather** uses
  [Open-Meteo](https://open-meteo.com).

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the code layout.

## Known limitations

- macOS still shows its own volume and brightness overlay next to NotchMio's. Hiding it needs an event tap
  (Accessibility permission); that is on the roadmap.
- The visualizer is decorative. It does not analyse the audio.

## Roadmap

- [ ] Replace the system volume and brightness HUD (optional event tap)
- [ ] File shelf: drop files on the notch, AirDrop them
- [ ] Clipboard history
- [ ] Lyrics for the current track
- [ ] Per-app volume
- [ ] Sparkle updates, Homebrew cask
- [ ] Localization (Türkçe first)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Keep features small, behind a setting, and free of tracking.

## Credits and license

NotchMio is MIT-licensed, see [LICENSE](LICENSE). It bundles
[mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD-3-Clause, © Jonas van den Berg and contributors).
Weather data: [Open-Meteo.com](https://open-meteo.com) (CC BY 4.0).

NotchMio was written from scratch. It contains no code from other notch apps.
