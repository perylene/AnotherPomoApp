import SwiftUI

struct StatisticsView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.dismiss) private var dismiss
    @State private var showingClearAlert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Статистика")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    Text("Всего отмечено: \(elapsedDescription(timer.totalTrackedSeconds))")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Готово") { dismiss() }
            }

            if timer.history.isEmpty {
                ContentUnavailableView(
                    "Пока нет сессий",
                    systemImage: "chart.bar.xaxis",
                    description: Text("Запустите таймер — здесь появится история.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    Section("Последние 10 запусков") {
                        ForEach(timer.history) { record in
                            HStack(spacing: 12) {
                                Image(systemName: record.completed ? "checkmark.circle.fill" : "stop.circle")
                                    .foregroundStyle(record.completed ? .mint : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(record.presetName)
                                        .fontWeight(.medium)
                                    Text(record.startedAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(elapsedDescription(record.elapsedSeconds))
                                        .monospacedDigit()
                                    Text(record.completed ? "завершено" : "остановлено")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
                .listStyle(.inset)
            }

            if !timer.history.isEmpty {
                HStack {
                    Button("Очистить историю", role: .destructive) {
                        showingClearAlert = true
                    }
                    Spacer()
                    Text("Хранятся последние 10 сессий")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(24)
        .frame(width: 490, height: 500)
        .alert("Очистить историю?", isPresented: $showingClearAlert) {
            Button("Очистить", role: .destructive) { timer.clearHistory() }
            Button("Отмена", role: .cancel) { }
        } message: {
            Text("Это удалит сохранённые запуски с этого Mac.")
        }
    }
}

private func elapsedDescription(_ seconds: Int) -> String {
    let hours = seconds / 3_600
    let minutes = (seconds % 3_600) / 60
    let remainder = seconds % 60
    if hours > 0 { return "\(hours) ч \(minutes) мин" }
    if minutes > 0 { return "\(minutes) мин" }
    return "\(remainder) сек"
}
