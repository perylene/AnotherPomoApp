import XCTest
@testable import AnotherPomoApp

final class TimerPresentationTests: XCTestCase {
    @MainActor
    private func isolated(_ verify: (PomodoroTimer) -> Void) throws {
        let suite = "TimerPresentationTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        verify(PomodoroTimer(defaults: defaults))
    }

    func testEndBehaviorRoundTrip() {
        for behavior in EndBehavior.allCases {
            XCTAssertEqual(EndBehavior(behavior.switching), behavior)
        }
        XCTAssertEqual(EndBehavior(ModeSwitching()), .wait)
        XCTAssertEqual(EndBehavior(.init(enabled: false, automaticStart: true)), .stay)
    }

    @MainActor
    func testCompletionRejectsOldClickAndImmediateSpace() throws {
        try isolated { timer in
            let start = ContinuousClock.now
            timer.start(timer.chosen, instant: start)
            let old = timer.sessionID
            let end = start + .seconds(1500)
            XCTAssertTrue(timer.acceptsPrimaryAction(for: old, at: end - .seconds(1)))
            timer.tick(end)
            XCTAssertFalse(timer.acceptsPrimaryAction(for: old, at: end + .seconds(1)))
            XCTAssertFalse(timer.acceptsPrimaryAction(for: nil, at: end + .milliseconds(100)))
            XCTAssertTrue(timer.acceptsPrimaryAction(for: nil, at: end + .milliseconds(351)))
            XCTAssertEqual(timer.actionTitle, "Start Break")
            XCTAssertTrue(timer.menuHint.contains("complete"))
        }
    }

    @MainActor
    func testNextMatchesLongBreakAndOldStopDoesNotApply() throws {
        try isolated { timer in
            let start = ContinuousClock.now
            timer.updateSwitching(EndBehavior.automatic.switching)
            timer.updateLongBreakSettings(.init(enabled: true, minutes: 22, interval: 1))
            timer.start(timer.chosen, instant: start)
            let id = timer.sessionID
            XCTAssertEqual(timer.nextPreset?.name, "Long Break")
            XCTAssertEqual(timer.nextPreset?.minutes, 22)
            XCTAssertTrue(timer.menuHint.contains("automatically"))
            timer.tick(start + .seconds(1500))
            XCTAssertEqual(timer.activePreset?.name, "Long Break")
            XCTAssertEqual(timer.nextPreset?.name, "Focus")
            XCTAssertFalse(timer.acceptsPrimaryAction(for: id, at: start + .seconds(1501)))
            timer.stop(at: start + .seconds(1502))
        }
    }

    @MainActor
    func testEndProjectionAndNoSwitch() throws {
        try isolated { timer in
            let start = ContinuousClock.now
            let date = Date(timeIntervalSince1970: 1000)
            timer.updateSwitching(EndBehavior.stay.switching)
            timer.start(timer.chosen, at: date, instant: start)
            timer.tick(start + .seconds(61))
            XCTAssertEqual(timer.projectedEnd(at: start + .seconds(61), date: date.addingTimeInterval(61)),
                           date.addingTimeInterval(1500))
            XCTAssertNil(timer.nextPreset)
            XCTAssertEqual(timer.upcoming.title, "1 min 1 sec elapsed")
            timer.stop(at: start + .seconds(62))
            XCTAssertNil(timer.projectedEnd())
        }
    }

    func testRelativeDates() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let calendar = Calendar(identifier: .gregorian)
        func since(_ seconds: Double) -> String {
            TimerText.since(now.addingTimeInterval(-seconds), now: now, calendar: calendar)
        }
        XCTAssertEqual(since(59), "Just now")
        XCTAssertEqual(since(60), "1 min ago")
        XCTAssertEqual(since(86400), "Yesterday")
        XCTAssertEqual(since(7 * 86400), "7 days ago")
        XCTAssertFalse(since(42 * 86400).contains("ago"))
        XCTAssertEqual(TimerText.started(now, now: now), "started just now")
        XCTAssertEqual(TimerText.started(now.addingTimeInterval(-42 * 86400), now: now, calendar: calendar),
                       "started on \(since(42 * 86400))")
    }

    func testStoppedAndInterruptedDurations() {
        func label(_ elapsed: Int, _ status: SessionStatus, planned: Int = 1500) -> String {
            TimerText.duration(.init(id: 1, startedAt: .now, offset: 0, presetName: "Focus",
                                     plannedSeconds: planned, elapsedSeconds: elapsed,
                                     status: status, automatic: false))
        }
        XCTAssertEqual(label(720, .stopped), "12 of 25 min")
        XCTAssertEqual(label(0, .stopped), "00:00 / 25:00")
        XCTAssertEqual(label(754, .quit), "12:34 / 25:00")
        XCTAssertEqual(label(1, .stopped, planned: 3660), "0:00:01 / 1:01:00")
        XCTAssertEqual(label(0, .interrupted), "—")
        XCTAssertEqual(label(1500, .completed), "25 min")
    }
}
