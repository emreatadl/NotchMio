import NotchMioCore
import SwiftUI

struct WeatherCard: View {
    @EnvironmentObject private var weather: WeatherService

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let report = weather.report {
                HStack(spacing: 6) {
                    Image(systemName: report.condition.symbol(isDay: report.isDay))
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 22))
                    Text("\(Self.degrees(report.temperature))°")
                        .font(.system(size: 26, weight: .semibold))
                }
                Text(report.condition.label)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                if let today = report.days.first {
                    Text("H \(Self.degrees(today.high))°  L \(Self.degrees(today.low))°")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                if let place = weather.placeName {
                    Label(place, systemImage: "location.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                switch weather.status {
                case .needsLocationPermission:
                    Text("Allow location, or set a city in Settings.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Location Settings") { WeatherService.openLocationSettings() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.blue)
                case .failed(let message):
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Button("Retry") { weather.refreshNow() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.blue)
                default:
                    ProgressView().controlSize(.small)
                }
            }
        }
    }

    static func degrees(_ value: Double) -> Int {
        value.isFinite ? Int(value.rounded()) : 0
    }
}
