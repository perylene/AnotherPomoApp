import XCTest
@testable import AnotherPomoApp

final class LastSessionTests: XCTestCase {
    @MainActor
    func testStartTimeSurvivesRelaunchAndCanBeComparedAWeekLater() throws {
        let suiteName = "AnotherPomoAppTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let url = FileManager.default.temporaryDirectory.appending(path: suiteName + "/history.sqlite")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let firstRun = PomodoroTimer(defaults: defaults, historyURL: url)
        firstRun.start(Preset(name: "Focus", minutes: 25), at: start)

        let nextRun = PomodoroTimer(defaults: defaults, historyURL: url)
        let saved = try XCTUnwrap(nextRun.lastSession)
        XCTAssertEqual(saved.startedAt, start)
        XCTAssertEqual(saved.plannedSeconds, 25 * 60)
        XCTAssertEqual(start.addingTimeInterval(7 * 24 * 60 * 60).timeIntervalSince(saved.startedAt), 604_800)
    }
}
