import Foundation

/// Mapping of WMO weather interpretation codes (as used by Open-Meteo) to symbols and text.
public enum WeatherCondition: Equatable, Sendable {
    case clear, mainlyClear, partlyCloudy, overcast, fog
    case drizzle, freezingDrizzle, rain, heavyRain, freezingRain
    case snow, snowGrains, rainShowers, snowShowers
    case thunderstorm, thunderstormHail, unknown

    public init(wmoCode code: Int) {
        switch code {
        case 0: self = .clear
        case 1: self = .mainlyClear
        case 2: self = .partlyCloudy
        case 3: self = .overcast
        case 45, 48: self = .fog
        case 51, 53, 55: self = .drizzle
        case 56, 57: self = .freezingDrizzle
        case 61, 63: self = .rain
        case 65: self = .heavyRain
        case 66, 67: self = .freezingRain
        case 71, 73, 75: self = .snow
        case 77: self = .snowGrains
        case 80, 81, 82: self = .rainShowers
        case 85, 86: self = .snowShowers
        case 95: self = .thunderstorm
        case 96, 99: self = .thunderstormHail
        default: self = .unknown
        }
    }

    /// SF Symbol name for the condition.
    public func symbol(isDay: Bool) -> String {
        switch self {
        case .clear: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case .mainlyClear, .partlyCloudy: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case .overcast: return "cloud.fill"
        case .fog: return "cloud.fog.fill"
        case .drizzle: return "cloud.drizzle.fill"
        case .freezingDrizzle, .freezingRain: return "cloud.sleet.fill"
        case .rain: return "cloud.rain.fill"
        case .heavyRain: return "cloud.heavyrain.fill"
        case .snow, .snowShowers: return "cloud.snow.fill"
        case .snowGrains: return "snowflake"
        case .rainShowers: return isDay ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill"
        case .thunderstorm: return "cloud.bolt.fill"
        case .thunderstormHail: return "cloud.bolt.rain.fill"
        case .unknown: return "questionmark.circle"
        }
    }

    public var label: String {
        switch self {
        case .clear: return "Clear"
        case .mainlyClear: return "Mostly clear"
        case .partlyCloudy: return "Partly cloudy"
        case .overcast: return "Overcast"
        case .fog: return "Fog"
        case .drizzle: return "Drizzle"
        case .freezingDrizzle: return "Freezing drizzle"
        case .rain: return "Rain"
        case .heavyRain: return "Heavy rain"
        case .freezingRain: return "Freezing rain"
        case .snow: return "Snow"
        case .snowGrains: return "Snow grains"
        case .rainShowers: return "Showers"
        case .snowShowers: return "Snow showers"
        case .thunderstorm: return "Thunderstorm"
        case .thunderstormHail: return "Thunderstorm, hail"
        case .unknown: return "Unknown"
        }
    }
}

public enum TemperatureUnit: String, CaseIterable, Sendable {
    case celsius, fahrenheit
    public var symbol: String { self == .celsius ? "°C" : "°F" }
}

/// Weather as shown in the notch.
public struct WeatherReport: Equatable, Sendable {
    public struct Day: Equatable, Sendable {
        public var date: Date
        public var condition: WeatherCondition
        public var high: Double
        public var low: Double
    }

    public var temperature: Double
    public var apparentTemperature: Double
    public var condition: WeatherCondition
    public var isDay: Bool
    public var windSpeed: Double
    public var days: [Day]
    public var unit: TemperatureUnit
    public var fetchedAt: Date
}

/// Client-side model of the free Open-Meteo API (https://open-meteo.com, no API key, CC BY 4.0).
public enum OpenMeteo {
    public static func forecastURL(latitude: Double, longitude: Double, unit: TemperatureUnit) -> URL {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "4"),
            URLQueryItem(name: "temperature_unit", value: unit.rawValue),
        ]
        return components.url!
    }

    public static func geocodingURL(city: String) -> URL {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: city),
            URLQueryItem(name: "count", value: "1"),
            URLQueryItem(name: "format", value: "json"),
        ]
        return components.url!
    }

    struct ForecastResponse: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let apparent_temperature: Double
            let weather_code: Int
            let is_day: Int
            let wind_speed_10m: Double
        }
        struct Daily: Decodable {
            let time: [String]
            let weather_code: [Int]
            let temperature_2m_max: [Double]
            let temperature_2m_min: [Double]
        }
        let current: Current
        let daily: Daily
    }

    struct GeocodingResponse: Decodable {
        struct Place: Decodable {
            let name: String
            let latitude: Double
            let longitude: Double
            let country: String?
        }
        let results: [Place]?
    }

    public struct Place: Equatable, Sendable {
        public var name: String
        public var latitude: Double
        public var longitude: Double
    }

    public static func decodeForecast(_ data: Data, unit: TemperatureUnit, now: Date = Date()) throws -> WeatherReport {
        let response = try JSONDecoder().decode(ForecastResponse.self, from: data)
        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.dateFormat = "yyyy-MM-dd"

        let daily = response.daily
        let count = min(daily.time.count, daily.weather_code.count, daily.temperature_2m_max.count, daily.temperature_2m_min.count)
        let days: [WeatherReport.Day] = (0..<count).compactMap { index in
            guard let date = dayFormatter.date(from: daily.time[index]) else { return nil }
            return WeatherReport.Day(
                date: date,
                condition: WeatherCondition(wmoCode: daily.weather_code[index]),
                high: daily.temperature_2m_max[index],
                low: daily.temperature_2m_min[index]
            )
        }

        return WeatherReport(
            temperature: response.current.temperature_2m,
            apparentTemperature: response.current.apparent_temperature,
            condition: WeatherCondition(wmoCode: response.current.weather_code),
            isDay: response.current.is_day == 1,
            windSpeed: response.current.wind_speed_10m,
            days: days,
            unit: unit,
            fetchedAt: now
        )
    }

    public static func decodePlace(_ data: Data) throws -> Place? {
        let response = try JSONDecoder().decode(GeocodingResponse.self, from: data)
        guard let first = response.results?.first else { return nil }
        return Place(name: first.name, latitude: first.latitude, longitude: first.longitude)
    }
}
