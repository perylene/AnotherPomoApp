import XCTest
@testable import AnotherPomoApp

final class CSVTests: XCTestCase {
    @MainActor
    func testAllSessionsAndModesInOneRowEach() async throws {
        let name = "AnotherPomoAppTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        let folder = FileManager.default.temporaryDirectory.appending(path: name)
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: folder)
        }
        let database = folder.appending(path: "history.sqlite")
        let output = folder.appending(path: "history.csv")
        let timer = PomodoroTimer(defaults: defaults, historyURL: database)
        timer.updateLongBreakSettings(.init(enabled: true, minutes: 15, interval: 2))
        timer.updateSwitching(.init(enabled: true, automaticStart: true))
        var now = ContinuousClock.now
        timer.start(timer.modes[0], instant: now)
        for _ in 0..<12 {
            now += .seconds(timer.remainingSeconds)
            timer.tick(now)
        }
        timer.tick(now + .seconds(7))
        XCTAssertEqual(timer.history.count, 10)
        try await timer.exportCSV(to: output)
        func lines() throws -> [String] {
            try String(contentsOf: output, encoding: .utf8).split(whereSeparator: \.isNewline).map(String.init)
        }
        let rows = try lines()
        XCTAssertEqual(rows.count, 14)
        XCTAssertTrue(rows.allSatisfy { $0.components(separatedBy: ",").count == 10 })
        XCTAssertTrue(rows[1].hasSuffix(",Focus,,1500,1500,Completed,Manual"))
        XCTAssertTrue(rows[2].hasSuffix(",Break,Short,300,300,Completed,Automatic"))
        XCTAssertTrue(rows[4].hasSuffix(",Break,Long,900,900,Completed,Automatic"))
        XCTAssertTrue(rows[13].hasSuffix(",Focus,,1500,7,Running,Automatic"))
        timer.stop(at: now + .seconds(10), quitting: true)
        let next = PomodoroTimer(defaults: defaults, historyURL: database)
        XCTAssertEqual(next.allTimeStats.startedCount, 13)
        try await next.exportCSV(to: output)
        XCTAssertTrue(try lines().last!.hasSuffix(",10,Quit,Automatic"))
        next.clearHistory()
        try await next.exportCSV(to: output)
        XCTAssertEqual(try lines().count, 4)
        next.clearAllStatistics()
        try await next.exportCSV(to: output)
        XCTAssertEqual(try lines().count, 1)
    }

    func testUncleanExitDoesNotInventElapsedTime() throws {
        let store = try SessionStore(url: nil)
        _ = try store.begin(at: Date(), preset: Preset.defaults[0], automatic: false)
        try store.recover()
        try store.recover()
        XCTAssertEqual(try store.recent().first?.status, .interrupted)
        let (stats, _) = try store.summary()
        XCTAssertEqual(stats.startedCount, 1)
        XCTAssertEqual(stats.elapsedSeconds, 0)
        XCTAssertEqual(stats.completedCount, 0)
    }
}
