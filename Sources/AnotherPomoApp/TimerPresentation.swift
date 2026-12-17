import Foundation

enum EndBehavior: String, CaseIterable {
    case stay = "Keep the current mode"
    case wait = "Select the next mode and wait"
    case automatic = "Start the next timer automatically"

    init(_ value: ModeSwitching) {
        self = !value.enabled ? .stay : value.automaticStart ? .automatic : .wait
    }

    var switching: ModeSwitching {
        ModeSwitching(enabled: self != .stay, automaticStart: self == .automatic)
    }

    var description: String {
        switch self {
        case .stay: "Start the same mode again when you’re ready."
        case .wait: "After Focus, Break is selected. You decide when to start."
        case .automatic: "Focus and Break repeat until you press Stop."
        }
    }
}

enum TimerText {
    static func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                          to: calendar.startOfDay(for: now)).day ?? 0
        if days == 0 { return "Today" }
        if days == 1 { return "Yesterday" }
        let sameYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = sameYear ? "MMM d" : "MMM d, yyyy"
        return formatter.string(from: date)
    }

    static func since(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let age = Int(now.timeIntervalSince(date))
        if age < 60 { return "Just now" }
        if age < 3600 { return "\(age / 60) min ago" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        if days == 0 { return "\(age / 3600) hr ago" }
        if days == 1 { return "Yesterday" }
        if days <= 30 { return "\(days) days ago" }
        return day(date, now: now, calendar: calendar)
    }

    static func started(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let relative = since(date, now: now, calendar: calendar)
        switch relative {
        case "Just now": return "started just now"
        case "Yesterday": return "started yesterday"
        default: return relative.hasSuffix("ago") ? "started \(relative)" : "started on \(relative)"
        }
    }

    static func duration(_ record: SessionRecord) -> String {
        switch record.status {
        case .interrupted: return "—"
        case .stopped, .quit:
            if record.elapsedSeconds > 0 && record.elapsedSeconds % 60 == 0 && record.plannedSeconds < 3600 {
                return "\(record.elapsedSeconds / 60) of \(record.plannedSeconds / 60) min"
            }
            func clockDuration(_ s: Int) -> String {
                let minutes = String(format: "%02d:%02d", s / 60 % 60, s % 60)
                return record.plannedSeconds >= 3600 ? "\(s / 3600):" + minutes : minutes
            }
            return "\(clockDuration(record.elapsedSeconds)) / \(clockDuration(record.plannedSeconds))"
        default: return elapsedDescription(record.elapsedSeconds)
        }
    }
}

extension PomodoroTimer {
    var chosen: Preset { modes[selectedMode] }
    var actionTitle: String { isRunning ? "Stop" : "Start \(chosen.name)" }

    var upcoming: (title: String, detail: String) {
        if let next = nextPreset {
            let title = "\(next.name) · \(elapsedDescription(next.minutes * 60))"
            return (title, switching.automaticStart ? "Starts automatically" : "Start manually when ready")
        }
        let total = (activePreset?.minutes ?? 0) * 60
        return ("\(elapsedDescription(max(0, total - remainingSeconds))) elapsed",
                "\(elapsedDescription(total)) total")
    }

    var menuHint: String {
        if let activePreset, let end = projectedEnd() {
            let next = nextPreset == nil ? "No automatic switch" : "Next: \(upcoming.title) · \(upcoming.detail)"
            return "\(activePreset.name) · Ends at \(TimerText.clock(end))\n\(next)"
        }
        if didFinish { return "Timer complete\n\(chosen.name) selected · Click to open" }
        return "AnotherPomoApp\n\(chosen.name) · \(elapsedDescription(chosen.minutes * 60))"
    }
}
