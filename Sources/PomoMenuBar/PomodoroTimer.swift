import Foundation
import Combine

struct Preset: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var minutes: Int
    var tint: String

    static let defaults = [
        Preset(name: "Фокус", minutes: 25, tint: "coral"),
        Preset(name: "Перерыв", minutes: 5, tint: "mint")
    ]
}

struct SessionRecord: Identifiable, Codable {
    var id: UUID = UUID()
    var presetName: String
    var startedAt: Date
    var elapsedSeconds: Int
    var plannedSeconds: Int
    var completed: Bool
}

@MainActor
final class PomodoroTimer: ObservableObject {
    @Published private(set) var presets: [Preset]
    @Published private(set) var history: [SessionRecord]
    @Published private(set) var isRunning = false
    @Published private(set) var activePreset: Preset?
    @Published private(set) var remainingSeconds = 0
    @Published private(set) var currentTime = Date()

    private let presetsKey = "pomo.presets.v1"
    private let historyKey = "pomo.history.v1"
    private var ticker: AnyCancellable?
    private var startedAt: Date?
    private var endDate: Date?
    private var plannedSeconds = 0

    init() {
        presets = Self.load([Preset].self, key: presetsKey) ?? Preset.defaults
        history = Self.load([SessionRecord].self, key: historyKey) ?? []
        startClock()
    }

    var menuBarTitle: String {
        let clock = currentTime.formatted(date: .omitted, time: .shortened)
        guard isRunning else { return clock }
        return "\(clock) · \(formatted(remainingSeconds))"
    }

    var totalTrackedSeconds: Int {
        history.reduce(0) { $0 + $1.elapsedSeconds }
    }

    func start(_ preset: Preset) {
        if isRunning { stop() }
        activePreset = preset
        plannedSeconds = max(1, preset.minutes) * 60
        remainingSeconds = plannedSeconds
        startedAt = Date()
        endDate = Date().addingTimeInterval(TimeInterval(plannedSeconds))
        isRunning = true
    }

    func stop() {
        guard isRunning, let preset = activePreset, let start = startedAt else { return }
        let elapsed = max(0, min(plannedSeconds, Int(Date().timeIntervalSince(start))))
        if elapsed > 0 {
            appendHistory(SessionRecord(
                presetName: preset.name,
                startedAt: start,
                elapsedSeconds: elapsed,
                plannedSeconds: plannedSeconds,
                completed: false
            ))
        }
        clearActiveTimer()
    }

    func updatePresets(_ updated: [Preset]) {
        presets = updated.map { preset in
            var copy = preset
            copy.name = copy.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Без названия" : copy.name
            copy.minutes = min(max(copy.minutes, 1), 180)
            return copy
        }
        save(presets, key: presetsKey)
    }

    func clearHistory() {
        history = []
        save(history, key: historyKey)
    }

    func formatted(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private func startClock() {
        ticker = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] now in self?.tick(now) }
    }

    private func tick(_ now: Date) {
        currentTime = now
        guard isRunning, let end = endDate, let start = startedAt, let preset = activePreset else { return }
        remainingSeconds = max(0, Int(end.timeIntervalSince(now).rounded(.up)))
        guard remainingSeconds == 0 else { return }
        appendHistory(SessionRecord(
            presetName: preset.name,
            startedAt: start,
            elapsedSeconds: plannedSeconds,
            plannedSeconds: plannedSeconds,
            completed: true
        ))
        clearActiveTimer()
    }

    private func clearActiveTimer() {
        isRunning = false
        activePreset = nil
        startedAt = nil
        endDate = nil
        plannedSeconds = 0
        remainingSeconds = 0
    }

    private func appendHistory(_ record: SessionRecord) {
        history.insert(record, at: 0)
        history = Array(history.prefix(10))
        save(history, key: historyKey)
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
