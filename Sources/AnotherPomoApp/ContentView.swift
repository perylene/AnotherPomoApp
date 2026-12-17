import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @State private var isShowingSettings = false
    @State private var isShowingStats = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                contextLabel
                Spacer()
                ToolbarButton(symbol: "chart.bar.xaxis", help: "Statistics") {
                    isShowingStats = true
                }
                ToolbarButton(symbol: "gearshape", help: "Settings") {
                    isShowingSettings = true
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            .frame(height: 42)
            .padding(.leading, 24)
            .padding(.trailing, 16)
            .padding(.top, 8)

            Text(timer.formatted(timer.isRunning ? timer.remainingSeconds : timer.chosen.minutes * 60))
                .font(.system(size: 60, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(height: 88)
            Group {
                if timer.isRunning {
                    let info = timer.upcoming
                    VStack(spacing: 4) {
                        Text(info.title).font(.system(size: 15, weight: .semibold)).monospacedDigit()
                        Text(info.detail).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    VStack(spacing: 6) {
                        Picker("Mode", selection: $timer.selectedMode) {
                            ForEach(Array(timer.modes.enumerated()), id: \.element.id) { index, preset in
                                Text(preset.name).tag(index)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        HStack(spacing: 0) {
                            Text("⌘1 to start").frame(maxWidth: .infinity)
                            Text("⌘2 to start").frame(maxWidth: .infinity)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 40)
            .frame(height: 72)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: timer.isRunning)

            let hideWindow = Binding(
                get: { timer.closeWindowOnStart },
                set: { timer.updateCloseWindowOnStart($0) }
            )
            let hideLabel = "Hide window on start"
            HStack(spacing: 8) {
                Text(hideLabel)
                    .frame(height: 28)
                    .contentShape(Rectangle())
                    .onTapGesture { hideWindow.wrappedValue.toggle() }
                    .accessibilityHidden(true)
                Toggle(hideLabel, isOn: hideWindow)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            .controlSize(.mini)
            .tint(.gray)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .help("Keep the timer running in the menu bar")
            .fixedSize()
            .frame(height: 36)
            .disabled(timer.isRunning)
            .opacity(timer.isRunning ? 0 : 1)
            .accessibilityHidden(timer.isRunning)

            let capturedSession = timer.sessionID
            Button {
                timer.performPrimaryAction(expected: capturedSession)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: timer.isRunning ? "stop.fill" : "play.fill")
                        .font(.system(size: 14))
                    Text(timer.actionTitle)
                }
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .frame(width: 196, height: 38)
                .contentShape(Capsule())
            }
            .modifier(GlassControlStyle())
            .buttonBorderShape(.capsule)
            .help("\(timer.actionTitle) (Space)")
            .id(capturedSession)
            .frame(height: 54)
            .padding(.bottom, 20)
        }
        .background(.regularMaterial)
        .sheet(isPresented: $isShowingSettings) {
            SettingsView().environmentObject(timer)
        }
        .sheet(isPresented: $isShowingStats) {
            StatisticsView().environmentObject(timer)
        }
    }

    @ViewBuilder private var contextLabel: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let preset = timer.activePreset, let end = timer.projectedEnd() {
                Text(preset.name).fontWeight(.medium)
                Text("Ends at \(TimerText.clock(end))").foregroundStyle(.secondary)
            } else if let last = timer.lastSession {
                let recent = timer.history.first.flatMap { $0.startedAt == last.startedAt ? $0 : nil }
                if let recent {
                    let status = recent.status == .quit ? "stopped on quit" : recent.status.label.lowercased()
                    Text("\(recent.presetName) \(status)")
                        .fontWeight(.medium)
                } else {
                    Text("Last timer").fontWeight(.medium)
                }
                TimelineView(.periodic(from: last.startedAt, by: 60)) { context in
                    let duration = recent.map(TimerText.duration) ?? elapsedDescription(last.plannedSeconds)
                    let started = TimerText.started(last.startedAt, now: context.date)
                    Text(recent?.status == .interrupted ? "Duration unknown, \(started)" : "\(duration), \(started)")
                }
                .foregroundStyle(.secondary)
            }
            if let error = timer.storageError {
                Label("Session history unavailable", systemImage: "exclamationmark.triangle")
                    .help(error)
            }
        }
        .font(.system(size: 12))
        .lineLimit(1)
    }
}

private struct ToolbarButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 36, height: 36)
                .background(.primary.opacity(hovered ? 0.09 : 0), in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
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
