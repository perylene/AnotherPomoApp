import Foundation
import Combine
import AppKit

struct Preset: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var minutes: Int
    static let defaults = [
        Preset(name: "Focus", minutes: 25),
        Preset(name: "Break", minutes: 5)
    ]

    static func withFixedNames(_ pair: [Preset]) -> [Preset] {
        zip(pair, defaults).map { Preset(id: $0.id, name: $1.name, minutes: $0.minutes) }
    }
}

struct ModeSwitching: Codable, Equatable {
    var enabled = true
    var automaticStart = false
}

struct AllTimeStats {
    var startedCount = 0
    var completedCount = 0
    var elapsedSeconds = 0
}

struct LastSession {
    var startedAt: Date
    var plannedSeconds: Int
}

struct LongBreakSettings: Codable, Equatable {
    var enabled = false
    var minutes = 15
    var interval = 4

    var isValid: Bool {
        (1...779).contains(minutes) && (1...12).contains(interval)
    }
}

private struct Cycle: Codable {
    var settings = LongBreakSettings()
    var focusCount = 0
    var selection = 0

    var longBreakDue: Bool {
        settings.enabled && focusCount >= settings.interval
    }

    func afterCompletion(switching: Bool) -> Cycle {
        var next = self
        if selection == 0 && settings.enabled {
            next.focusCount = focusCount % settings.interval + 1
        } else if selection == 1 && longBreakDue {
            next.focusCount = 0
        }
        if switching { next.selection = 1 - selection }
        return next
    }
}

@MainActor
final class PomodoroTimer: ObservableObject {
    @Published private var cycle = Cycle()
    private let cycleKey = "pomo.cycle.v1"
    private let switchingKey = "pomo.mode-switching.v1"
    @Published private(set) var switching: ModeSwitching
    var longBreakSettings: LongBreakSettings { cycle.settings }
    var selectedMode: Int {
        get { cycle.selection }
        set {
            guard !isRunning, presets.indices.contains(newValue), newValue != cycle.selection else { return }
            cycle.selection = newValue
            save(cycle, key: cycleKey)
        }
    }

    // The second slot becomes a long break when due, including for Command-2.
    var modes: [Preset] {
        var result = modes(for: cycle)
        if let activePreset { result[cycle.selection] = activePreset }
        return result
    }

    var nextPreset: Preset? {
        guard switching.enabled, isRunning else { return nil }
        let next = cycle.afterCompletion(switching: true)
        return modes(for: next)[next.selection]
    }

    private func modes(for cycle: Cycle) -> [Preset] {
        var result = presets
        if cycle.longBreakDue {
            result[1].name = "Long Break"
            result[1].minutes = cycle.settings.minutes
        }
        return result
    }
    @Published private(set) var presets: [Preset]
    @Published private(set) var history: [SessionRecord] = []
    @Published private(set) var allTimeStats = AllTimeStats()
    @Published private(set) var isRunning = false
    @Published private(set) var didFinish = false
    @Published private(set) var closeWindowOnStart: Bool
    @Published private(set) var playSoundOnCompletion: Bool
    @Published private(set) var activePreset: Preset?
    @Published private(set) var remainingSeconds = 0
    @Published private(set) var lastSession: LastSession?

    @Published private(set) var storageError: String?
    private var store: SessionStore?
    private var activeID: Int64?
    let historyURL: URL?
    private let presetsKey = "pomo.presets.v1"
    private let closeWindowOnStartKey = "pomo.close-window-on-start.v1"
    private let soundKey = "pomo.play-completion-sound.v1"
    private let defaults: UserDefaults
    private let soundPlayer: @MainActor () -> Void
    private var ticker: AnyCancellable?
    var isClockRunning: Bool { ticker != nil }
    // Elapsed time includes sleep but is independent of changes to the wall clock.
    private var startInstant: ContinuousClock.Instant?
    private var plannedSeconds = 0
    private(set) var sessionID: UUID?
    private var lastCompletion: ContinuousClock.Instant?

    // Ignore input aimed at a different session and clicks already in flight at expiry.
    func acceptsPrimaryAction(for expected: UUID?, at now: ContinuousClock.Instant = .now) -> Bool {
        guard expected == sessionID else { return false }
        if let lastCompletion, now < lastCompletion + .milliseconds(350) { return false }
        return true
    }

    func projectedEnd(at now: ContinuousClock.Instant = .now, date: Date = Date()) -> Date? {
        guard let startInstant, isRunning else { return nil }
        let remaining = now.duration(to: startInstant + .seconds(plannedSeconds)).components
        return date.addingTimeInterval(Double(remaining.seconds) + Double(remaining.attoseconds) / 1e18)
    }

    init(defaults: UserDefaults = .standard, historyURL: URL? = nil,
         soundPlayer: @escaping @MainActor () -> Void = PomodoroTimer.playGlass) {
        self.defaults = defaults
        self.historyURL = historyURL
        self.soundPlayer = soundPlayer
        let savedPresets = Self.load([Preset].self, key: presetsKey, defaults: defaults) ?? Preset.defaults
        presets = Self.validPresets(savedPresets) ? Preset.withFixedNames(savedPresets) : Preset.defaults
        switching = Self.load(ModeSwitching.self, key: switchingKey, defaults: defaults) ?? ModeSwitching()
        closeWindowOnStart = defaults.object(forKey: closeWindowOnStartKey) as? Bool ?? true
        playSoundOnCompletion = defaults.bool(forKey: soundKey)
        if let saved = Self.load(Cycle.self, key: cycleKey, defaults: defaults),
           saved.settings.isValid, presets.indices.contains(saved.selection),
           (0...saved.settings.interval).contains(saved.focusCount) {
            cycle = saved
        }
        do {
            let database = try SessionStore(url: historyURL)
            try database.recover()
            history = try database.recent()
            (allTimeStats, lastSession) = try database.summary()
            store = database
            let legacy = ["pomo.history.v1", "pomo.all-time-stats.v1", "pomo.last-session.v1"]
            if legacy.contains(where: { defaults.object(forKey: $0) != nil }) {
                cycle.focusCount = 0
                save(cycle, key: cycleKey)
                legacy.forEach { defaults.removeObject(forKey: $0) }
            }
        } catch { storageError = SessionStore.errorMessage(for: error) }
    }

    func updateLongBreakSettings(_ settings: LongBreakSettings) {
        guard settings.isValid, settings != cycle.settings else { return }
        if settings.enabled != cycle.settings.enabled || settings.interval != cycle.settings.interval {
            cycle.focusCount = 0
        }
        cycle.settings = settings
        save(cycle, key: cycleKey)
    }

    func updateSwitching(_ settings: ModeSwitching) {
        switching = settings
        save(settings, key: switchingKey)
    }

    private func advanceCycle() {
        cycle = cycle.afterCompletion(switching: switching.enabled)
        save(cycle, key: cycleKey)
    }

    func start(_ preset: Preset, at now: Date = Date(), instant: ContinuousClock.Instant = .now) {
        guard (1...779).contains(preset.minutes) else { return }
        if isRunning { stop(at: instant) }
        selectedMode = preset.id == presets[1].id ? 1 : 0
        beginSession(preset, at: now, instant: instant, automatic: false)
    }

    private func beginSession(_ preset: Preset, at now: Date, instant: ContinuousClock.Instant, automatic: Bool) {
        sessionID = UUID()
        if !automatic { lastCompletion = nil }
        do {
            activeID = try store?.begin(at: now, preset: preset, automatic: automatic)
        } catch { storageError = SessionStore.errorMessage(for: error) }
        didFinish = false
        allTimeStats.startedCount += 1
        activePreset = preset
        plannedSeconds = preset.minutes * 60
        lastSession = LastSession(startedAt: now, plannedSeconds: plannedSeconds)
        remainingSeconds = plannedSeconds
        startInstant = instant
        if !isRunning {
            isRunning = true
            startClock()
        }
    }

    func stop(at now: ContinuousClock.Instant = .now, quitting: Bool = false) {
        tick(now, stopping: true, quitting: quitting)
    }

    private static func validPresets(_ presets: [Preset]) -> Bool {
        presets.count == 2 && presets[0].id != presets[1].id &&
            presets.allSatisfy { (1...779).contains($0.minutes) }
    }

    func updatePresets(_ updated: [Preset]) {
        guard Self.validPresets(updated) else { return }
        presets = Preset.withFixedNames(updated)
        save(presets, key: presetsKey)
    }

    func clearHistory() {
        guard let store else { return }
        do {
            try store.clearRecent()
            history = try store.recent()
        } catch { storageError = SessionStore.errorMessage(for: error) }
    }

    func clearAllStatistics() {
        guard let store else { return }
        do {
            try store.clearAll()
            (allTimeStats, lastSession) = try store.summary()
            history = []
            cycle.focusCount = 0
            save(cycle, key: cycleKey)
        } catch { storageError = SessionStore.errorMessage(for: error) }
    }

    func exportCSV(to destination: URL) async throws {
        guard let historyURL, store != nil else { throw CocoaError(.fileReadUnknown) }
        let elapsed = plannedSeconds - remainingSeconds
        try await Task.detached(priority: .userInitiated) {
            try SessionStore(url: historyURL, readOnly: true).export(to: destination, activeSeconds: elapsed)
        }.value
    }

    func updateCloseWindowOnStart(_ enabled: Bool) {
        closeWindowOnStart = enabled
        defaults.set(enabled, forKey: closeWindowOnStartKey)
    }

    func updatePlaySoundOnCompletion(_ enabled: Bool) {
        playSoundOnCompletion = enabled
        defaults.set(enabled, forKey: soundKey)
    }

    func acknowledgeCompletion() {
        didFinish = false
    }

    func formatted(_ seconds: Int) -> String {
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        }
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private func startClock() {
        ticker?.cancel()
        ticker = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick(.now) }
    }

    func tick(_ now: ContinuousClock.Instant, stopping: Bool = false, quitting: Bool = false) {
        guard isRunning, let instant = startInstant, activePreset != nil else { return }
        let elapsed = min(plannedSeconds, max(0, Int(instant.duration(to: now).components.seconds)))
        let completed = elapsed == plannedSeconds
        if !completed && !stopping {
            remainingSeconds = plannedSeconds - elapsed
            return
        }
        if let store, let activeID {
            do {
                try store.finish(activeID, elapsed: elapsed, status: completed ? .completed : (quitting ? .quit : .stopped))
                history = try store.recent()
                (allTimeStats, lastSession) = try store.summary()
            } catch { storageError = SessionStore.errorMessage(for: error) }
        }
        activeID = nil
        activePreset = nil
        if completed {
            lastCompletion = now
            advanceCycle()
        }
        if completed && !stopping && switching.enabled && switching.automaticStart {
            // Start one fresh session on wake, without logging cycles during sleep.
            beginSession(modes[selectedMode], at: Date(), instant: now, automatic: true)
        } else {
            didFinish = completed
            clearActiveTimer()
        }
        if completed && playSoundOnCompletion {
            playCompletionSound()
        }
    }

    func playCompletionSound() {
        soundPlayer()
    }

    private static func playGlass() {
        guard let sound = NSSound(named: NSSound.Name("Glass")) else { return }
        if sound.isPlaying { sound.stop() }
        sound.play()
    }

    private func clearActiveTimer() {
        sessionID = nil
        ticker?.cancel()
        ticker = nil
        isRunning = false
        startInstant = nil
        plannedSeconds = 0
        remainingSeconds = 0
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String, defaults: UserDefaults) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

}

func elapsedDescription(_ seconds: Int) -> String {
    let days = seconds / 86_400
    let hours = (seconds % 86_400) / 3_600
    let minutes = (seconds % 3_600) / 60
    let remainder = seconds % 60

    var components: [String] = []
    if days > 0 { components.append("\(days) day\(days == 1 ? "" : "s")") }
    if hours > 0 { components.append("\(hours) hr") }
    if minutes > 0 { components.append("\(minutes) min") }
    if remainder > 0 { components.append("\(remainder) sec") }
    return components.isEmpty ? "0 sec" : components.joined(separator: " ")
}
