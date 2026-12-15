import XCTest
@testable import AnotherPomoApp

final class SessionTests: XCTestCase {
    @MainActor
    private func isolated(_ check: (PomodoroTimer, UserDefaults) throws -> Void) throws {
        let name = "AnotherPomoAppTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let url = FileManager.default.temporaryDirectory.appending(path: name + "/history.sqlite")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try check(PomodoroTimer(defaults: defaults, historyURL: url), defaults)
    }

    @MainActor
    func testCycleAlternatesOnlyOnCompletion() throws {
        try isolated { timer, _ in
            let start = ContinuousClock.now
            XCTAssertFalse(timer.longBreakSettings.enabled)
            for _ in 1...5 {
                timer.start(timer.modes[0], instant: start)
                timer.tick(start + .seconds(1500))
                XCTAssertEqual(timer.selectedMode, 1)
                XCTAssertEqual(timer.modes[1].minutes, 5)
                XCTAssertFalse(timer.isClockRunning)
                timer.start(timer.modes[1], instant: start)
                timer.stop(at: start + .seconds(1))
                XCTAssertEqual(timer.selectedMode, 1)
                timer.start(timer.modes[1], instant: start)
                timer.tick(start + .seconds(300))
                XCTAssertEqual(timer.selectedMode, 0)
                XCTAssertFalse(timer.isRunning)
            }
        }
    }

    @MainActor
    func testLongBreakSurvivesRelaunchAndStop() throws {
        try isolated { timer, defaults in
            let start = ContinuousClock.now
            timer.updateLongBreakSettings(LongBreakSettings(enabled: true))
            timer.start(timer.modes[0], instant: start)
            timer.stop(at: start + .seconds(2))
            XCTAssertEqual(timer.selectedMode, 0)
            for _ in 1...3 {
                timer.start(timer.modes[0], instant: start)
                timer.tick(start + .seconds(1500))
                XCTAssertEqual(timer.modes[1].minutes, 5)
                timer.start(timer.modes[1], instant: start)
                timer.tick(start + .seconds(300))
            }
            let next = PomodoroTimer(defaults: defaults)
            next.start(next.modes[0], instant: start)
            next.tick(start + .seconds(1500))
            let restored = PomodoroTimer(defaults: defaults)
            XCTAssertEqual(restored.selectedMode, 1)
            XCTAssertEqual(restored.modes[1].minutes, 15)
            restored.start(restored.modes[1], instant: start)
            restored.stop(at: start + .seconds(10))
            XCTAssertEqual(restored.modes[1].name, "Long Break")
            restored.start(restored.modes[1], instant: start)
            restored.tick(start + .seconds(900))
            XCTAssertEqual(restored.history.first?.presetName, "Long Break")
            XCTAssertEqual(restored.selectedMode, 0)
            XCTAssertEqual(restored.modes[1].name, "Break")
        }
    }

    @MainActor
    func testCustomCycleAndDisable() throws {
        try isolated { timer, _ in
            let instant = ContinuousClock.now
            var custom = timer.presets
            custom[0].name = "Write"
            custom[1].name = "Tea"
            timer.updatePresets(custom)
            timer.updateLongBreakSettings(.init(enabled: true, minutes: 18, interval: 1))
            timer.start(timer.modes[0], instant: instant)
            timer.tick(instant + .seconds(1500))
            XCTAssertEqual(timer.modes[1].minutes, 18)
            timer.updateLongBreakSettings(.init())
            XCTAssertEqual(timer.modes[1].name, "Break")
            XCTAssertEqual(timer.modes[1].minutes, 5)
        }
    }

    @MainActor
    func testDeadlineAndDuplicateEvents() throws {
        try isolated { timer, _ in
            let start = ContinuousClock.now
            timer.start(timer.presets[1], instant: start)
            timer.tick(start + .milliseconds(299_999))
            XCTAssertEqual(timer.remainingSeconds, 1)
            timer.stop(at: start + .seconds(300))
            timer.tick(start + .seconds(600))
            timer.stop()
            XCTAssertTrue(timer.didFinish)
            XCTAssertEqual(timer.history.count, 1)
            XCTAssertEqual(timer.allTimeStats.completedCount, 1)
            XCTAssertEqual(timer.allTimeStats.elapsedSeconds, 300)
            timer.acknowledgeCompletion()
            XCTAssertFalse(timer.didFinish)
        }
    }

    @MainActor
    func testHistoryLimitAndIndependentResets() throws {
        try isolated { timer, defaults in
            let start = ContinuousClock.now
            for n in 1...12 {
                timer.start(timer.presets[0], instant: start)
                timer.stop(at: start + .seconds(n))
            }
            XCTAssertEqual(timer.history.map(\.elapsedSeconds), Array((3...12).reversed()))
            XCTAssertEqual(timer.allTimeStats.elapsedSeconds, 78)
            timer.clearHistory()
            let next = PomodoroTimer(defaults: defaults, historyURL: timer.historyURL)
            XCTAssertEqual(next.history.map(\.elapsedSeconds), [2, 1])
            XCTAssertEqual(next.allTimeStats.startedCount, 12)
            XCTAssertNotNil(next.lastSession)
            next.clearAllStatistics()
            let cleared = PomodoroTimer(defaults: defaults, historyURL: timer.historyURL)
            XCTAssertNil(cleared.lastSession)
            XCTAssertEqual(cleared.allTimeStats.elapsedSeconds, 0)
            XCTAssertEqual(cleared.allTimeStats.startedCount, 0)
        }
    }

    @MainActor
    func testResetDuringSession() throws {
        try isolated { timer, defaults in
            let start = ContinuousClock.now
            timer.start(timer.presets[1], instant: start)
            timer.clearAllStatistics()
            timer.tick(start + .seconds(500))
            let next = PomodoroTimer(defaults: defaults, historyURL: timer.historyURL)
            XCTAssertEqual(next.allTimeStats.startedCount, 1)
            XCTAssertEqual(next.allTimeStats.completedCount, 1)
            XCTAssertEqual(next.allTimeStats.elapsedSeconds, 300)
        }
    }

    @MainActor
    func testLegacyHistoryIsDiscardedButSettingsSurvive() throws {
        try isolated { _, defaults in
            defaults.set(Data("[]".utf8), forKey: "pomo.history.v1")
            defaults.set(Data("{}".utf8), forKey: "pomo.all-time-stats.v1")
            defaults.set(true, forKey: "pomo.play-completion-sound.v1")
            let timer = PomodoroTimer(defaults: defaults)
            XCTAssertNil(defaults.object(forKey: "pomo.history.v1"))
            XCTAssertNil(defaults.object(forKey: "pomo.all-time-stats.v1"))
            XCTAssertNil(timer.lastSession)
            XCTAssertEqual(timer.allTimeStats.startedCount, 0)
            XCTAssertTrue(timer.playSoundOnCompletion)
        }
    }

    @MainActor
    func testDefaultsAndPersistence() throws {
        try isolated { timer, defaults in
            XCTAssertTrue(timer.closeWindowOnStart)
            XCTAssertFalse(timer.playSoundOnCompletion)
            timer.updateCloseWindowOnStart(false)
            timer.updatePlaySoundOnCompletion(true)
            var presets = timer.presets
            presets[0].minutes = 779
            presets[1].name = " Tea "
            timer.updatePresets(presets)
            let next = PomodoroTimer(defaults: defaults)
            XCTAssertFalse(next.closeWindowOnStart)
            XCTAssertTrue(next.playSoundOnCompletion)
            XCTAssertEqual(next.presets[0].minutes, 779)
            XCTAssertEqual(next.presets[1].name, "Break")
        }
    }

    @MainActor
    func testSwitchingOffKeepsSelectionAndNeverStarts() throws {
        try isolated { timer, defaults in
            XCTAssertEqual(timer.switching, ModeSwitching(enabled: true, automaticStart: false))
            timer.updateSwitching(.init(enabled: false, automaticStart: true))
            let next = PomodoroTimer(defaults: defaults)
            let start = ContinuousClock.now
            for mode in 0...1 {
                next.start(next.modes[mode], instant: start)
                next.tick(start + .seconds(1500))
                XCTAssertEqual(next.selectedMode, mode)
                XCTAssertFalse(next.isRunning)
                XCTAssertTrue(next.didFinish)
            }
        }
    }

    @MainActor
    func testContinuousCycleAndStop() throws {
        try isolated { timer, defaults in
            timer.updateSwitching(.init(enabled: true, automaticStart: true))
            timer.updateLongBreakSettings(.init(enabled: true, minutes: 15, interval: 2))
            let next = PomodoroTimer(defaults: defaults)
            var now = ContinuousClock.now
            next.start(next.modes[0], instant: now)
            for duration in [5, 25, 15, 25, 5, 25] {
                now += .seconds(next.remainingSeconds)
                next.tick(now)
                XCTAssertTrue(next.isRunning && next.isClockRunning)
                XCTAssertFalse(next.didFinish)
                XCTAssertEqual(next.remainingSeconds, duration * 60)
                XCTAssertEqual(next.activePreset?.minutes, duration)
            }
            XCTAssertEqual(next.allTimeStats.startedCount, 7)
            XCTAssertEqual(next.allTimeStats.completedCount, 6)
            XCTAssertEqual(next.history.filter { $0.presetName == "Long Break" }.count, 1)
            next.stop(at: now + .seconds(20))
            next.tick(now + .seconds(3000))
            XCTAssertFalse(next.isRunning || next.isClockRunning)
            XCTAssertEqual(next.allTimeStats.startedCount, 7)
            XCTAssertEqual(next.history.first?.elapsedSeconds, 20)
        }
    }

    @MainActor
    func testLateWakeAndStopAtDeadline() throws {
        try isolated { timer, _ in
            timer.updateSwitching(.init(enabled: true, automaticStart: true))
            let start = ContinuousClock.now
            timer.start(timer.modes[0], instant: start)
            timer.tick(start + .seconds(7200))
            XCTAssertEqual(timer.remainingSeconds, 300)
            XCTAssertEqual(timer.history.count, 1)
            timer.stop(at: start + .seconds(7500))
            XCTAssertFalse(timer.isRunning)
            XCTAssertEqual(timer.allTimeStats.startedCount, 2)
        }
    }

    @MainActor
    func testOldNamesAreReplacedWithoutChangingDurations() throws {
        try isolated { _, defaults in
            let old = [Preset(name: "Write", minutes: 42), Preset(name: "Tea", minutes: 9)]
            defaults.set(try JSONEncoder().encode(old), forKey: "pomo.presets.v1")
            let next = PomodoroTimer(defaults: defaults)
            XCTAssertEqual(next.presets.map(\.name), ["Focus", "Break"])
            XCTAssertEqual(next.presets.map(\.minutes), [42, 9])
        }
    }

    @MainActor
    func testInvalidPresetsAndDamagedStorage() throws {
        try isolated { timer, defaults in
            var invalid = timer.presets
            invalid[0].minutes = 0
            timer.updatePresets(invalid)
            timer.start(invalid[0])
            XCTAssertFalse(timer.isRunning)
            XCTAssertEqual(timer.presets[0].minutes, 25)
            for data in [Data("bad".utf8), Data("[]".utf8), try JSONEncoder().encode(invalid)] {
                defaults.set(data, forKey: "pomo.presets.v1")
                XCTAssertEqual(PomodoroTimer(defaults: defaults).presets.map(\.minutes), [25, 5])
            }
        }
    }

    @MainActor
    func testFormatting() throws {
        try isolated { timer, _ in
            XCTAssertEqual(timer.formatted(3599), "59:59")
            XCTAssertEqual(timer.formatted(3600), "1:00:00")
            XCTAssertEqual(timer.formatted(46740), "12:59:00")
            XCTAssertEqual(elapsedDescription(86401), "1 day 1 sec")
            XCTAssertEqual(elapsedDescription(0), "0 sec")
        }
    }

    @MainActor
    func testSoundOnlyOnCompletionOrExplicitPreview() throws {
        try isolated { _, defaults in
            var plays = 0
            let timer = PomodoroTimer(defaults: defaults, soundPlayer: { plays += 1 })
            let instant = ContinuousClock.now
            let preset = timer.presets[1]
            timer.start(preset, instant: instant)
            timer.tick(instant + .seconds(300))
            XCTAssertEqual(plays, 0)
            timer.playCompletionSound()
            XCTAssertEqual(plays, 1)
            XCTAssertFalse(timer.playSoundOnCompletion)
            timer.updatePlaySoundOnCompletion(true)
            timer.start(preset, instant: instant)
            timer.stop(at: instant + .seconds(10))
            XCTAssertEqual(plays, 1)
            timer.start(preset, instant: instant)
            timer.tick(instant + .seconds(300))
            timer.tick(instant + .seconds(301))
            XCTAssertEqual(plays, 2)
        }
    }

    @MainActor
    func testWallTimeAndElapsedTimeAreIndependent() throws {
        try isolated { timer, _ in
            let instant = ContinuousClock.now
            let oldDate = Date(timeIntervalSince1970: 1_700_000_000)
            timer.start(timer.presets[0], at: oldDate, instant: instant)
            timer.tick(instant + .seconds(10))
            XCTAssertEqual(timer.remainingSeconds, 1490)
            timer.stop(at: instant + .seconds(30))
            XCTAssertEqual(timer.history.first?.startedAt, oldDate)
            XCTAssertEqual(timer.history.first?.elapsedSeconds, 30)
        }
    }

    @MainActor
    func testRunningTimerCanBeReleased() throws {
        try isolated { _, defaults in
            weak var reference: PomodoroTimer?
            autoreleasepool {
                let timer = PomodoroTimer(defaults: defaults)
                timer.start(timer.presets[0])
                reference = timer
            }
            XCTAssertNil(reference)
        }
    }
}
