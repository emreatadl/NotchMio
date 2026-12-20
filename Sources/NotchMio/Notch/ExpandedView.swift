import NotchMioCore
import SwiftUI

/// The open notch: a header row level with the notch, then the selected tab.
struct ExpandedView: View {
    @ObservedObject var viewModel: NotchViewModel
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var caffeinate: CaffeinateService

    var body: some View {
        let metrics = viewModel.metrics
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                HStack(spacing: 4) {
                    ForEach(visibleTabs, id: \.self) { tab in
                        HeaderButton(symbol: tab.symbol, isOn: viewModel.tab == tab) { viewModel.tab = tab }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)

                Spacer().frame(width: metrics.notchSize.width)

                HStack(spacing: 4) {
                    HeaderButton(
                        symbol: caffeinate.isActive ? "cup.and.saucer.fill" : "cup.and.saucer",
                        isOn: caffeinate.isActive,
                        help: caffeinate.isActive ? "Allow sleep" : "Keep awake"
                    ) { caffeinate.toggle() }
                    HeaderButton(symbol: "gearshape.fill", isOn: false, help: "Settings") {
                        SettingsWindowController.shared.show()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 18)
            }
            .frame(height: metrics.headerHeight)

            Group {
                switch viewModel.tab {
                case .home: HomeView()
                case .timer: TimerPanel()
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .onChange(of: settings.timerEnabled) { _, enabled in
            if !enabled && viewModel.tab == .timer { viewModel.tab = .home }
        }
    }

    private var visibleTabs: [NotchTab] {
        settings.timerEnabled ? NotchTab.allCases : [.home]
    }
}

struct HeaderButton: View {
    let symbol: String
    let isOn: Bool
    var help: String? = nil
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 22)
                .background(
                    Capsule().fill(.white.opacity(isOn ? 0.18 : (isHovering ? 0.1 : 0)))
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(help ?? "")
    }
}

struct HomeView: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            if settings.nowPlayingEnabled {
                NowPlayingCard().frame(maxWidth: .infinity, alignment: .leading)
            }
            if settings.calendarEnabled {
                CalendarCard().frame(width: 172, alignment: .leading)
            }
            if settings.weatherEnabled {
                WeatherCard().frame(width: 116, alignment: .leading)
            }
            if !settings.nowPlayingEnabled && !settings.calendarEnabled && !settings.weatherEnabled {
                Text("Turn on widgets in Settings")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
