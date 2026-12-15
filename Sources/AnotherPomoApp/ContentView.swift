import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @State private var isShowingSettings = false
    @State private var isShowingStats = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                lastSessionLabel
                Spacer()
                HStack(spacing: 8) {
                    ToolbarButton(symbol: "chart.bar.xaxis", help: "Statistics") {
                        isShowingStats = true
                    }
                    ToolbarButton(symbol: "gearshape", help: "Settings") {
                        isShowingSettings = true
                    }
                    .keyboardShortcut(",", modifiers: .command)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)

            Spacer(minLength: 6)

            let modes = timer.modes
            Text(timer.formatted(timer.isRunning
                ? timer.remainingSeconds
                : modes[timer.selectedMode].minutes * 60))
                .font(.system(size: 60, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Spacer(minLength: 8)
            VStack(spacing: 8) {
                Picker("Mode", selection: $timer.selectedMode) {
                    ForEach(Array(modes.enumerated()), id: \.element.id) { index, preset in
                        Text(preset.name).tag(index)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(timer.isRunning)
                HStack(spacing: 0) {
                    Text("⌘1")
                        .frame(maxWidth: .infinity)
                    Text("⌘2")
                        .frame(maxWidth: .infinity)
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 42)
            Spacer(minLength: 12)
            Button(timer.closeWindowOnStart ? "Auto-close: On" : "Auto-close: Off") {
                timer.updateCloseWindowOnStart(!timer.closeWindowOnStart)
            }
            .buttonStyle(.plain)
            .font(.caption2)
            .foregroundStyle(Color.primary.opacity(timer.closeWindowOnStart ? 0.72 : 0.52))
            .help("Toggle closing the window when a timer starts")
            .padding(.bottom, 4)
            .disabled(timer.isRunning)
            .accessibilityHidden(timer.isRunning)
            .opacity(timer.isRunning ? 0 : 1)
            Button {
                guard !isShowingSettings, !isShowingStats,
                      NSApp.keyWindow?.identifier?.rawValue == "pomo-main-window" else { return }
                if timer.isRunning {
                    timer.stop()
                } else {
                    startPreset(timer.modes[timer.selectedMode])
                }
            } label: {
                HStack(spacing: 10) {
                    Text(timer.isRunning ? "Stop" : "Ready to start")
                    Image(systemName: timer.isRunning ? "stop.fill" : "arrow.right")
                        .font(.system(size: 15, weight: .semibold))
                }
                .font(.system(size: 23, weight: .semibold, design: .rounded))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .modifier(GlassControlStyle())
            .buttonBorderShape(.capsule)
            .keyboardShortcut(.space, modifiers: [])
            .help(timer.isRunning ? "Stop (Space)" : "Start (Space)")
            .padding(.bottom, 20)
        }
        .background {
            Group {
                Button("Start first mode") { startShortcut(0) }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Start second mode") { startShortcut(1) }
                    .keyboardShortcut("2", modifiers: .command)
            }
            .disabled(timer.isRunning || isShowingSettings || isShowingStats)
            .opacity(0.001)
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
        .background(.regularMaterial)
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
                .environmentObject(timer)
        }
        .sheet(isPresented: $isShowingStats) {
            StatisticsView()
                .environmentObject(timer)
        }
    }

    private var lastSessionLabel: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let last = timer.lastSession {
                Text("Last: \(elapsedDescription(last.plannedSeconds))")
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    Text(relativeTime(last.startedAt, now: context.date))
                }
            } else {
                Text("No sessions yet")
                Text("Just now").hidden()
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    private func relativeTime(_ date: Date, now: Date) -> String {
        if abs(now.timeIntervalSince(date)) < 1 { return "Just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: now)
    }

    private func startPreset(_ preset: Preset) {
        timer.start(preset)
        if timer.closeWindowOnStart { hideMainWindowAfterTimerStart() }
    }

    private func startShortcut(_ index: Int) {
        guard timer.presets.indices.contains(index), !timer.isRunning,
              NSApp.keyWindow?.identifier?.rawValue == "pomo-main-window",
              !isShowingSettings, !isShowingStats else { return }
        startPreset(timer.modes[index])
    }

    private func hideMainWindowAfterTimerStart() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            guard timer.isRunning, let window = NSApp.windows.first(
                where: { $0.identifier?.rawValue == "pomo-main-window" }
            ) else { return }
            window.orderOut(nil)
        }
    }
}

private struct ToolbarButton: View {
    let symbol: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 34, height: 34)
        }
        .modifier(GlassControlStyle())
        .buttonBorderShape(.circle)
        .help(help)
        .accessibilityLabel(help)
    }
}

private struct GlassControlStyle: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.buttonStyle(.glass)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

