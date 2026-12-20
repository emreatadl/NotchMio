# Architecture

```
Sources/
  NotchMioCore/                 Pure Foundation, unit-tested (also on Linux)
    NotchLayout.swift        NotchPresentation (what to show) + NotchMetrics (how big)
    NowPlaying.swift         NowPlayingInfo, adapter stream parser, AppleScript parser
    Countdown.swift          Timer state machine
    Weather.swift            WMO codes, Open-Meteo client model
    LevelQuantizer.swift     Tells user brightness changes from auto-brightness drift
    Formatting.swift
  NotchMio/
    App/                     @main, menu bar extra, app delegate
    Core/                    AppEnvironment (owns everything), AppSettings, TransientCenter
    Notch/                   Panel, controller (screens + hover), view model, shape, views
    Features/
      NowPlaying/            Providers (adapter, AppleScript), service, card
      HUD/                   Volume (Core Audio), brightness (DisplayServices), battery (IOKit)
      Calendar/ Weather/ Timer/ Caffeinate/
    Settings/                Settings window
```

## Data flow

```
services (ObservableObject)  ──objectWillChange──▶  NotchViewModel.recompute()
                                                        │
                       NotchPresentation.resolve(isExpanded, hud, musicPlaying, timerActive)
                                                        │
                                   NotchRootView draws NotchShape at metrics.size(for:)
```

- **Precedence:** expanded > transient HUD > music > timer > idle. It lives in one pure function,
  `NotchPresentation.resolve`, which is tested.
- **Transient activities** (volume, charging, event reminders, timer done) go through `TransientCenter`.
  A new one replaces the current one and restarts its hide timer.
- **One `NotchInstance` per screen.** Each has its own window and view model, and they share the services.

## The window

The panel is created once, at the largest size (`NotchMetrics.windowSize`), and never resized.
Only the SwiftUI shape inside animates. While collapsed, `ignoresMouseEvents = true` lets clicks reach
the menu bar. `NotchInstance.mouseMoved` compares the cursor with the visible shape's rect and opens or
closes the notch after a short delay.

## Threading

UI classes and services are `@MainActor`. Work off the main thread (adapter pipe, AppleScript polling,
brightness sampling) runs on private serial queues inside non-isolated classes. It returns to the main
actor through `onMain { }`.

## Adding a widget

1. Put its model or parsing in `NotchMioCore`, with tests.
2. Add a service in `Features/<Name>/` and own it in `AppEnvironment`.
3. Add a setting in `AppSettings` and a toggle in `SettingsView`.
4. Add a card to `HomeView`, or a new `NotchTab`.
5. If it needs a live activity, add a `NotchPresentation.CompactKind` case and give it a place in `resolve`.
