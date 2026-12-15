import SwiftUI
import UniformTypeIdentifiers

struct StatisticsView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.dismiss) private var dismiss
    @State private var showingClearRecentAlert = false
    @State private var showingClearAllAlert = false
    @State private var showingInfo = false
    @State private var exporting = false
    @State private var exportError: String?

    private var location: String {
        ((timer.historyURL ?? SessionStore.location).path as NSString).abbreviatingWithTildeInPath
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text("Statistics")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                        Button { showingInfo.toggle() } label: {
                            Image(systemName: "info.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Where is my history stored?")
                        .help("Session history is stored on this Mac at \(location)")
                        .popover(isPresented: $showingInfo) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Stored on this Mac").font(.headline)
                                Text(location).font(.system(.caption, design: .monospaced))
                                    .textSelection(.enabled)
                                Text("Only the last 10 sessions appear here. Export CSV includes all saved sessions.")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(width: 290, alignment: .leading)
                            .padding()
                        }
                    }
                    Text("All time")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: exportHistory) {
                    Label(exporting ? "Exporting…" : "Export CSV", systemImage: "square.and.arrow.up")
                }
                .disabled(exporting || (timer.history.isEmpty && !timer.isRunning) || timer.storageError != nil)
                Button("Done") { dismiss() }
            }

            HStack(spacing: 10) {
                StatisticMetric(title: "Started", value: "\(timer.allTimeStats.startedCount)")
                    .frame(width: 106)
                StatisticMetric(title: "Completed", value: "\(timer.allTimeStats.completedCount)")
                    .frame(width: 106)
                StatisticMetric(title: "Time logged", value: elapsedDescription(timer.allTimeStats.elapsedSeconds))
            }

            if let error = timer.storageError {
                ContentUnavailableView("History unavailable", systemImage: "exclamationmark.triangle",
                                       description: Text(error))
            } else if timer.history.isEmpty {
                ContentUnavailableView(
                    timer.isRunning ? "Session in progress" : "No recent sessions",
                    systemImage: "chart.bar.xaxis",
                    description: Text("Sessions appear here when they end.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    Section("Last 10 sessions") {
                        ForEach(timer.history) { record in
                            HStack(spacing: 12) {
                                Image(systemName: record.completed ? "checkmark.circle.fill" : "stop.circle")
                                    .foregroundStyle(record.completed ? .mint : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(record.presetName)
                                        .fontWeight(.medium)
                                    Text(englishDateTime(record.startedAt))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(record.status == .interrupted ? "—" : elapsedDescription(record.elapsedSeconds))
                                        .monospacedDigit()
                                    Text(record.status.label.lowercased())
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

            HStack {
                Button("Clear recent sessions", role: .destructive) {
                    showingClearRecentAlert = true
                }
                .disabled(timer.history.isEmpty || exporting)
                Spacer()
                Button(role: .destructive) {
                    showingClearAllAlert = true
                } label: {
                    Label("Clear all statistics", systemImage: "trash")
                        .foregroundStyle(.red)
                }
                .disabled(exporting || timer.storageError != nil)
            }
        }
        .padding(24)
        .frame(width: 490, height: 500)
        .alert("Clear recent sessions?", isPresented: $showingClearRecentAlert) {
            Button("Clear", role: .destructive) { timer.clearHistory() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Delete the last 10 finished or interrupted sessions from history and future exports. Older sessions and all-time totals stay intact.")
        }
        .alert("Clear all statistics?", isPresented: $showingClearAllAlert) {
            Button("Clear all", role: .destructive) { timer.clearAllStatistics() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Delete all saved history and reset totals on this Mac. A running timer will continue.")
        }
        .alert("Export failed", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("OK") { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
    }

    private func exportHistory() {
        let panel = NSSavePanel()
        panel.title = "Export session history"
        panel.prompt = "Export"
        panel.nameFieldLabel = "Save As:"
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.canCreateDirectories = true
        let date = Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        panel.nameFieldStringValue = "AnotherPomoApp-History-\(date).csv"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            exporting = true
            Task {
                defer { exporting = false }
                do { try await timer.exportCSV(to: url) }
                catch { exportError = "Could not save the CSV file. Check the destination and try again. Error \((error as NSError).code)." }
            }
        }
    }
}

private struct StatisticMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(.headline, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private func englishDateTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US")
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter.string(from: date)
}
