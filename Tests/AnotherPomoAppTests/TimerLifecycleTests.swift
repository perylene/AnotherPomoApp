import XCTest
@testable import AnotherPomoApp

final class TimerLifecycleTests: XCTestCase {
    @MainActor
    func testClockRunsOnlyDuringSessionsAndHandlesElapsedTime() throws {
        let suiteName = "AnotherPomoAppTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let timer = PomodoroTimer(defaults: defaults)
        let preset = Preset(name: "Focus", minutes: 1)
        let start = ContinuousClock.now
        XCTAssertFalse(timer.isClockRunning)

        timer.start(preset, instant: start)
        XCTAssertTrue(timer.isClockRunning)
        timer.tick(start + .seconds(15))
        XCTAssertEqual(timer.remainingSeconds, 45)
        timer.stop(at: start + .seconds(15))
        XCTAssertFalse(timer.isClockRunning)

        timer.start(preset, instant: start)
        XCTAssertTrue(timer.isClockRunning)
        // A late tick simulates the app resuming after the Mac was asleep.
        timer.tick(start + .seconds(120))
        XCTAssertFalse(timer.isRunning)
        XCTAssertFalse(timer.isClockRunning)
        XCTAssertTrue(timer.didFinish)
        XCTAssertEqual(timer.history.first?.elapsedSeconds, 60)
        XCTAssertEqual(timer.history.first?.completed, true)

        timer.start(preset)
        XCTAssertTrue(timer.isClockRunning)
        timer.stop()
        XCTAssertFalse(timer.isClockRunning)
    }
}
