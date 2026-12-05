import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @State private var isShowingSettings = false
    @State private var isShowingStats = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Pomo")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text(timer.currentTime.formatted(date: .abbreviated, time: .shortened))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 8) {
                    ToolbarButton(symbol: "chart.bar.xaxis", help: "Статистика") {
                        isShowingStats = true
                    }
                    ToolbarButton(symbol: "gearshape", help: "Настройки") {
                        isShowingSettings = true
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)

            Spacer(minLength: 28)

            TimerDisplay()

            Spacer(minLength: 30)

            HStack(spacing: 14) {
                ForEach(timer.presets) { preset in
                    PresetCard(preset: preset) {
                        timer.start(preset)
                    }
                }
            }
            .padding(.horizontal, 28)

            Spacer(minLength: 24)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
                .environmentObject(timer)
        }
        .sheet(isPresented: $isShowingStats) {
            StatisticsView()
                .environmentObject(timer)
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
                .background(.quaternary, in: Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

private struct TimerDisplay: View {
    @EnvironmentObject private var timer: PomodoroTimer

    var body: some View {
        VStack(spacing: 12) {
            Text(timer.isRunning ? timer.formatted(timer.remainingSeconds) : "Готовы начать?")
                .font(.system(size: timer.isRunning ? 76 : 36, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())

            if let preset = timer.activePreset {
                Label(preset.name, systemImage: "timer")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else {
                Text("Выберите режим ниже")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if timer.isRunning {
                Button("Остановить", role: .destructive) {
                    timer.stop()
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150)
        .animation(.snappy, value: timer.isRunning)
    }
}

private struct PresetCard: View {
    let preset: Preset
    let action: () -> Void

    private var color: Color {
        preset.tint == "mint" ? .mint : .orange
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 17) {
                Image(systemName: preset.tint == "mint" ? "cup.and.saucer.fill" : "sparkles")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(color)

                VStack(alignment: .leading, spacing: 3) {
                    Text(preset.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("\(preset.minutes) мин")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text("Начать")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .foregroundStyle(color)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 155, alignment: .leading)
            .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Начать: \(preset.name), \(preset.minutes) минут")
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(timer.currentTime.formatted(date: .omitted, time: .shortened))
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                Spacer()
                Text(timer.isRunning ? timer.formatted(timer.remainingSeconds) : "Pomo")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            if timer.isRunning, let preset = timer.activePreset {
                Button("Остановить «\(preset.name)»") { timer.stop() }
            } else {
                ForEach(timer.presets) { preset in
                    Button("Начать «\(preset.name)» · \(preset.minutes) мин") {
                        timer.start(preset)
                    }
                }
            }

            Divider()
            Button("Открыть Pomo") { openWindow(id: "main") }
            Button("Выйти из Pomo", role: .destructive) { NSApplication.shared.terminate(nil) }
        }
        .padding(14)
        .frame(width: 260)
    }
}
