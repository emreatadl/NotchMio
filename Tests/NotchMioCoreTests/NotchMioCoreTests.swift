import XCTest
@testable import NotchMioCore

final class NowPlayingTests: XCTestCase {
    func testFullPayloadThenDiff() {
        var state = AdapterStreamState()
        let full = #"{"type":"data","diff":false,"payload":{"title":"Song","artist":"Band","album":"LP","bundleIdentifier":"com.spotify.client","playing":true,"durationMicros":200000000,"elapsedTimeMicros":10000000,"timestampEpochMicros":1700000000000000}}"#
        guard case .changed(let info?) = state.apply(line: Data(full.utf8)) else { return XCTFail("expected info") }
        XCTAssertEqual(info.title, "Song")
        XCTAssertEqual(info.duration, 200)
        XCTAssertEqual(info.elapsedTime, 10)
        XCTAssertEqual(info.timestamp, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertTrue(info.isPlaying)

        let diff = #"{"type":"data","diff":true,"payload":{"playing":false,"album":null}}"#
        guard case .changed(let paused?) = state.apply(line: Data(diff.utf8)) else { return XCTFail("expected info") }
        XCTAssertFalse(paused.isPlaying)
        XCTAssertEqual(paused.album, "")
        XCTAssertEqual(paused.title, "Song")
    }

    func testEmptyPayloadMeansNothingPlaying() {
        var state = AdapterStreamState()
        XCTAssertEqual(state.apply(line: Data(#"{"type":"data","diff":false,"payload":{}}"#.utf8)), .changed(nil))
    }

    func testGarbageIsIgnored() {
        var state = AdapterStreamState()
        XCTAssertEqual(state.apply(line: Data("not json".utf8)), .ignored)
        XCTAssertEqual(state.apply(line: Data(#"{"type":"log"}"#.utf8)), .ignored)
    }

    func testArtworkIsDecoded() {
        let info = AdapterStreamState.info(from: ["title": "A", "playing": true, "artworkData": "AQID"])
        XCTAssertEqual(info?.artworkData, Data([1, 2, 3]))
    }

    func testElapsedExtrapolatesAndClamps() {
        let start = Date(timeIntervalSince1970: 0)
        var info = NowPlayingInfo(title: "x", isPlaying: true, duration: 100, elapsedTime: 10, timestamp: start)
        XCTAssertEqual(info.elapsed(at: start.addingTimeInterval(5)), 15, accuracy: 0.001)
        XCTAssertEqual(info.elapsed(at: start.addingTimeInterval(500)), 100, accuracy: 0.001)
        XCTAssertEqual(info.progress(at: start.addingTimeInterval(40))!, 0.5, accuracy: 0.001)
        info.isPlaying = false
        XCTAssertEqual(info.elapsed(at: start.addingTimeInterval(5)), 10, accuracy: 0.001)
    }

    func testLineBufferKeepsPartialLines() {
        var buffer = LineBuffer()
        XCTAssertEqual(buffer.append(Data("ab".utf8)), [])
        XCTAssertEqual(buffer.append(Data("c\nde\n\nf".utf8)), [Data("abc".utf8), Data("de".utf8)])
        XCTAssertEqual(buffer.append(Data("\n".utf8)), [Data("f".utf8)])
    }

    func testAppleScriptParserHandlesCommaDecimalsAndMilliseconds() {
        let s = AppleScriptNowPlayingParser.separator
        let output = ["Title", "Artist", "Album", "215000", "12,5", "playing"].joined(separator: s)
        let info = AppleScriptNowPlayingParser.parse(output, bundleIdentifier: "com.spotify.client", durationInMilliseconds: true)
        XCTAssertEqual(info?.duration, 215)
        XCTAssertEqual(info?.elapsedTime, 12.5)
        XCTAssertEqual(info?.isPlaying, true)
        XCTAssertNil(AppleScriptNowPlayingParser.parse("STOPPED", bundleIdentifier: "x", durationInMilliseconds: false))
    }
}

final class FormattingTests: XCTestCase {
    func testClock() {
        XCTAssertEqual(DurationFormatter.clock(0), "0:00")
        XCTAssertEqual(DurationFormatter.clock(-3), "0:00")
        XCTAssertEqual(DurationFormatter.clock(.nan), "0:00")
        XCTAssertEqual(DurationFormatter.clock(75.9), "1:15")
        XCTAssertEqual(DurationFormatter.clock(3725), "1:02:05")
    }

    func testCountdownRoundsUp() {
        XCTAssertEqual(DurationFormatter.countdown(0.2), "0:01")
        XCTAssertEqual(DurationFormatter.countdown(59.1), "1:00")
    }

    func testRelative() {
        let now = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(DurationFormatter.relative(until: now, from: now), "now")
        XCTAssertEqual(DurationFormatter.relative(until: now.addingTimeInterval(299), from: now), "in 5 min")
        XCTAssertEqual(DurationFormatter.relative(until: now.addingTimeInterval(7200), from: now), "in 2 h")
        XCTAssertEqual(DurationFormatter.relative(until: now.addingTimeInterval(5400), from: now), "in 1 h 30 min")
    }
}

final class CountdownTests: XCTestCase {
    func testLifecycle() {
        let t0 = Date(timeIntervalSince1970: 0)
        var timer = Countdown()
        XCTAssertFalse(timer.isActive)
        timer.start(duration: 60, now: t0)
        XCTAssertEqual(timer.remaining(at: t0.addingTimeInterval(20)), 40, accuracy: 0.001)
        timer.pause(now: t0.addingTimeInterval(20))
        XCTAssertEqual(timer.remaining(at: t0.addingTimeInterval(1000)), 40, accuracy: 0.001)
        timer.resume(now: t0.addingTimeInterval(100))
        XCTAssertEqual(timer.remaining(at: t0.addingTimeInterval(110)), 30, accuracy: 0.001)
        timer.add(60, now: t0.addingTimeInterval(110))
        XCTAssertEqual(timer.remaining(at: t0.addingTimeInterval(110)), 90, accuracy: 0.001)
        XCTAssertEqual(timer.total, 120)
        XCTAssertFalse(timer.isFinished(at: t0.addingTimeInterval(199)))
        XCTAssertTrue(timer.isFinished(at: t0.addingTimeInterval(200)))
        timer.cancel()
        XCTAssertFalse(timer.isActive)
    }

    func testZeroDurationIsIgnored() {
        var timer = Countdown()
        timer.start(duration: 0)
        XCTAssertFalse(timer.isActive)
    }
}

final class NotchLayoutTests: XCTestCase {
    func testVirtualSizesAndHoverArea() {
        for size in NotchMetrics.CapsuleSize.allCases {
            let panel = NotchMetrics.virtual(menuBarHeight: 30, size: size)
            XCTAssertEqual(panel.size(for: .idle), size.dimensions)
            XCTAssertEqual(panel.topInset + size.dimensions.height / 2, 15, accuracy: 0.5)
            XCTAssertGreaterThanOrEqual(panel.hoverSize(for: .expanded).height, panel.topInset + panel.expandedSize.height)
        }
        XCTAssertEqual(NotchMetrics.virtual(menuBarHeight: 30).notchSize, CGSize(width: 86, height: 20))
    }
    let metrics = NotchMetrics(notchSize: CGSize(width: 200, height: 32), hasPhysicalNotch: true)

    func testPrecedence() {
        XCTAssertEqual(NotchPresentation.resolve(isExpanded: true, hud: .volume, musicPlaying: true, timerActive: true), .expanded)
        XCTAssertEqual(NotchPresentation.resolve(isExpanded: false, hud: .volume, musicPlaying: true, timerActive: true), .hud(.volume))
        XCTAssertEqual(NotchPresentation.resolve(isExpanded: false, hud: nil, musicPlaying: true, timerActive: true), .compact(.music))
        XCTAssertEqual(NotchPresentation.resolve(isExpanded: false, hud: nil, musicPlaying: false, timerActive: true), .compact(.timer))
        XCTAssertEqual(NotchPresentation.resolve(isExpanded: false, hud: nil, musicPlaying: false, timerActive: false), .idle)
    }

    func testSizesGrowMonotonically() {
        let idle = metrics.size(for: .idle)
        let compact = metrics.size(for: .compact(.music))
        let hud = metrics.size(for: .hud(.volume))
        let expanded = metrics.size(for: .expanded)
        XCTAssertEqual(idle, CGSize(width: 200, height: 32))
        XCTAssertGreaterThan(compact.width, idle.width)
        XCTAssertGreaterThan(hud.width, compact.width)
        XCTAssertGreaterThan(expanded.width, hud.width)
        XCTAssertGreaterThan(expanded.height, idle.height)
        XCTAssertGreaterThan(metrics.size(for: .hud(.message)).height, hud.height)
        XCTAssertLessThan(metrics.size(for: .hud(.message)).height, expanded.height)
        XCTAssertGreaterThan(metrics.windowSize.width, expanded.width)
        XCTAssertGreaterThan(metrics.windowSize.height, expanded.height)
    }

    func testVirtualNotchHasUsableHeight() {
        let virtual = NotchMetrics.virtual(menuBarHeight: 0)
        XCTAssertFalse(virtual.hasPhysicalNotch)
        XCTAssertEqual(virtual.hoverSize(for: .idle).height, 24)
    }
}

final class WeatherTests: XCTestCase {
    func testCodes() {
        XCTAssertEqual(WeatherCondition(wmoCode: 0), .clear)
        XCTAssertEqual(WeatherCondition(wmoCode: 0).symbol(isDay: false), "moon.stars.fill")
        XCTAssertEqual(WeatherCondition(wmoCode: 65), .heavyRain)
        XCTAssertEqual(WeatherCondition(wmoCode: 99), .thunderstormHail)
        XCTAssertEqual(WeatherCondition(wmoCode: 1234), .unknown)
    }

    func testDecodeForecast() throws {
        let json = #"""
        {"current":{"temperature_2m":21.4,"apparent_temperature":20.1,"weather_code":2,"is_day":1,"wind_speed_10m":11.2},
         "daily":{"time":["2026-12-20","2026-12-21"],"weather_code":[2,61],"temperature_2m_max":[23.0,19.5],"temperature_2m_min":[14.0,12.2]}}
        """#
        let report = try OpenMeteo.decodeForecast(Data(json.utf8), unit: .celsius)
        XCTAssertEqual(report.temperature, 21.4)
        XCTAssertEqual(report.condition, .partlyCloudy)
        XCTAssertTrue(report.isDay)
        XCTAssertEqual(report.days.count, 2)
        XCTAssertEqual(report.days[1].condition, .rain)
    }

    func testDecodePlace() throws {
        let json = #"{"results":[{"name":"İstanbul","latitude":41.01,"longitude":28.95,"country":"Türkiye"}]}"#
        XCTAssertEqual(try OpenMeteo.decodePlace(Data(json.utf8))?.name, "İstanbul")
        XCTAssertNil(try OpenMeteo.decodePlace(Data("{}".utf8)))
    }

    func testURLs() {
        let url = OpenMeteo.forecastURL(latitude: 41.0082, longitude: 28.9784, unit: .fahrenheit).absoluteString
        XCTAssertTrue(url.contains("latitude=41.0082"))
        XCTAssertTrue(url.contains("temperature_unit=fahrenheit"))
        XCTAssertTrue(OpenMeteo.geocodingURL(city: "New York").absoluteString.contains("name=New%20York"))
    }
}

final class LevelChangeDetectorTests: XCTestCase {
    func testDriftIsIgnoredButJumpsAreReported() {
        var detector = LevelChangeDetector(minimumStep: 0.03)
        XCTAssertFalse(detector.accept(0.5))
        for step in 1...20 { XCTAssertFalse(detector.accept(0.5 + Double(step) * 0.005)) }
        XCTAssertTrue(detector.accept(0.6 + 0.0625))
    }
}
