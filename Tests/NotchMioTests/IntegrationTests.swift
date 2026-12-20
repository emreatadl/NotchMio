import XCTest
import AppKit
import NotchMioCore
@testable import NotchMio

private final class Player: NowPlayingProvider {
    var onUpdate: (@MainActor (NowPlayingInfo?) -> Void)?
    var onFailure: (@MainActor () -> Void)?
    let name = "Test player"
    var commands = [MediaCommand]()
    var position: Double?
    func start() {}
    func stop() {}
    func send(_ command: MediaCommand) { commands.append(command) }
    func seek(to seconds: TimeInterval) { position = seconds }
}

final class IntegrationTests: XCTestCase {
    @MainActor func testPanel() async throws {
        _ = NSApplication.shared
        let screen = try XCTUnwrap(NSScreen.main)
        let env = AppEnvironment.shared
        let panel = NotchInstance(screen: screen, environment: env)
        defer { panel.close(); env.timer.cancel(); env.transient.dismiss(); env.nowPlaying.stop() }
        var point = NSPoint(x: screen.frame.midX, y: screen.frame.maxY - 1)
        panel.pointerLocation = { point }
        panel.mouseMoved(to: point)
        try await Task.sleep(for: .seconds(env.settings.hoverDelay + 0.5))
        XCTAssertEqual(panel.viewModel.presentation, .expanded)
        point.y -= 400
        panel.mouseMoved(to: point)
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertEqual(panel.viewModel.presentation, .idle)
        let window = try XCTUnwrap(NSApp.windows.compactMap { $0 as? NotchPanel }.first)
        XCTAssertTrue(window.isVisible)
        let view = try XCTUnwrap(window.contentView)
        let area = NSRect(x: view.bounds.midX - 50, y: view.isFlipped ? 4 : view.bounds.maxY - 22, width: 100, height: 18)
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: area))
        view.cacheDisplay(in: area, to: bitmap)
        let alpha = bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2)?.alphaComponent ?? 0
        XCTAssertGreaterThan(alpha, 0.8, "Panel bounds: \(view.bounds), flipped: \(view.isFlipped)")
        env.timer.start(minutes: 1)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(panel.viewModel.presentation, .compact(.timer))
        let player = Player()
        env.nowPlaying.use(player)
        player.onUpdate?(.init(title: "Test", isPlaying: true, duration: 90))
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(panel.viewModel.presentation, .compact(.music))
        for kind in [TransientActivity.Kind.volume(level: 0.5, muted: false), .brightness(level: 0.7), .battery(level: 80, charging: true), .message(symbol: "timer", title: "Done", detail: nil)] {
            env.transient.show(kind, for: 0.3)
            try await Task.sleep(for: .milliseconds(100))
            XCTAssertEqual(panel.viewModel.presentation, .hud(TransientActivity(kind: kind).hudKind))
        }
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertEqual(panel.viewModel.presentation, .compact(.music))
    }

    @MainActor func testPlayer() async {
        let service = NowPlayingService(), player = Player()
        service.use(player)
        player.onUpdate?(.init(title: "Test", isPlaying: true, duration: 90))
        service.send(.togglePlayPause)
        XCTAssertFalse(service.isPlaying)
        service.seek(to: 30)
        XCTAssertEqual(player.position, 30)
        service.send(.play)
        service.send(.nextTrack)
        service.send(.previousTrack)
        XCTAssertEqual(player.commands, [.togglePlayPause, .play, .nextTrack, .previousTrack])
        service.stop()
        player.onUpdate?(.init(title: "Late", isPlaying: true))
        XCTAssertNil(service.info)
    }

    @MainActor func testReminder() async {
        let service = CalendarService()
        var ids = [String]()
        service.onReminder = { ids.append($0.id) }
        let events = [60, -60, 700, 120].map { seconds in
            CalendarService.Event(id: String(seconds), title: "Test", start: Date().addingTimeInterval(Double(seconds)), end: Date().addingTimeInterval(900), isAllDay: seconds == 120, color: .blue, location: nil)
        }
        service.checkReminders(events)
        service.checkReminders(events)
        XCTAssertEqual(ids, ["60"])
    }

    @MainActor func testTimerAndPower() async throws {
        let timer = TimerService(), power = CaffeinateService()
        defer { power.deactivate() }
        var finishes = 0
        timer.onFinish = { finishes += 1 }
        timer.start(minutes: 0.005)
        timer.togglePause()
        timer.add(minutes: 0.002)
        power.activate(for: 0.3)
        XCTAssertTrue(power.isActive)
        try await Task.sleep(for: .milliseconds(550))
        XCTAssertFalse(power.isActive)
        XCTAssertEqual(finishes, 0)
        timer.togglePause()
        try await Task.sleep(for: .milliseconds(700))
        XCTAssertEqual(finishes, 1)
        XCTAssertFalse(timer.isActive)
    }

    @MainActor func testWeather() async throws {
        guard ProcessInfo.processInfo.environment["NOTCHMIO_LIVE"] == "1" else { throw XCTSkip("Needs network") }
        let service = WeatherService()
        defer { service.stop() }
        service.configure(city: "Paris", unit: .fahrenheit)
        try await Task.sleep(for: .milliseconds(30))
        service.configure(city: "London", unit: .celsius)
        for _ in 0..<200 where service.report == nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertEqual(service.status, .ready)
        XCTAssertEqual(service.placeName, "London")
        XCTAssertEqual(service.report?.unit, .celsius)
        service.configure(city: "Paris", unit: .fahrenheit)
        XCTAssertNil(service.report)
        service.stop()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(service.status, .idle)
        XCTAssertNil(service.placeName)
    }
}

extension IntegrationTests {
    @MainActor func testAdapterProcess() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let script = folder.appendingPathComponent("fixture.pl")
        let log = folder.appendingPathComponent("commands")
        let source = #"""
        my $log = shift;
        if ($ARGV[0] eq 'stream') {
            $| = 1;
            print '{"type":"data","diff":false,"payload":{"title":"Fixture","playing":true,"durationMicros":90000000}}', "\n";
            sleep 10;
        } else {
            open my $out, '>>', $log or die;
            print $out "@ARGV\n";
        }
        """#
        try source.write(to: script, atomically: true, encoding: .utf8)
        let service = NowPlayingService()
        service.use(AdapterNowPlayingProvider(script: script, framework: log))
        defer { service.stop() }
        for _ in 0..<50 where !service.isPlaying { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertEqual(service.info?.title, "Fixture")
        service.send(.togglePlayPause)
        service.seek(to: 12.5)
        service.send(.nextTrack)
        service.send(.previousTrack)
        let expected = "send 2\nseek 12500000\nsend 4\nsend 5\n"
        for _ in 0..<50 {
            if (try? String(contentsOf: log, encoding: .utf8)) == expected { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTFail("Missing or reordered media commands")
    }
}
