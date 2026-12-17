import SwiftUI
import UniformTypeIdentifiers

struct StatisticsView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.dismiss) private var dismiss
    @State private var showingClearRecentAlert = false
    @State private var showingClearAllAlert = false
    @State private var showingInfo = false
    @State private var exporting = false
    @State private var exported = false
    @State private var recentIDs = [Int64]()
    @State private var historyChanged = false
    @State private var exportError: String?

    private var location: String {
        ((timer.historyURL ?? SessionStore.location).path as NSString).abbreviatingWithTildeInPath
    }

    private func revealHistory() {
        NSWorkspace.shared.activateFileViewerSelecting([timer.historyURL ?? SessionStore.location])
    }

    private var entries: [SessionRecord] { timer.history }
    private var recentCount: String {
        recentIDs.count == 1 ? "1 session" : "\(recentIDs.count) sessions"
    }

    private var actions: some View {
        Menu {
            Button("Show in Finder", action: revealHistory)
            Divider()
            Button("Clear Recent Sessions…", role: .destructive) {
                recentIDs = entries.map(\.id)
                showingClearRecentAlert = true
            }
            .disabled(entries.isEmpty || exporting || timer.storageError != nil)
            Button("Clear All Statistics…", role: .destructive) {
                showingClearAllAlert = true
            }
            .disabled(exporting || timer.storageError != nil ||
                      (timer.allTimeStats.startedCount == 0 && entries.isEmpty))
        } label: {
            Image(systemName: "ellipsis.circle").font(.system(size: 17))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("History actions")
        .help("History actions")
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
                                Text("Only the 10 most recent sessions appear here. CSV exports include all saved sessions.")
                                    .foregroundStyle(.secondary)
                                Button("Show in Finder", action: revealHistory)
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
                    Label(exported ? "Exported" : exporting ? "Exporting…" : "Export CSV…",
                          systemImage: exported ? "checkmark" : "square.and.arrow.up")
                }
                .disabled(exporting || (timer.history.isEmpty && !timer.isRunning) || timer.storageError != nil)
                actions
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }

            HStack(alignment: .top, spacing: 12) {
                StatisticMetric(title: "Started", value: "\(timer.allTimeStats.startedCount)")
                    .frame(width: 90)
                StatisticMetric(title: "Completed", value: "\(timer.allTimeStats.completedCount)")
                    .frame(width: 90)
                StatisticMetric(title: "Focus & breaks", value: elapsedDescription(timer.allTimeStats.elapsedSeconds))
                    .help("Total recorded time, including sessions stopped early.")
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
                Text("Recent sessions").font(.headline)
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, record in
                            if index == 0 || !Calendar.current.isDate(entries[index - 1].startedAt,
                                                                         inSameDayAs: record.startedAt) {
                                Text(TimerText.day(record.startedAt))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.top, index == 0 ? 0 : 12)
                                    .padding(.bottom, 4)
                            }
                            Divider()
                            HStack(spacing: 6) {
                                Text(TimerText.clock(record.startedAt))
                                    .frame(width: 72, alignment: .leading)
                                    .foregroundStyle(.secondary)
                                Text(record.presetName)
                                    .fontWeight(.medium)
                                    .frame(width: 88, alignment: .leading)
                                Text(record.status.label).foregroundStyle(.secondary)
                                Spacer(minLength: 0)
                                Text(TimerText.duration(record))
                                    .help(record.status == .interrupted ? "Duration unknown after an unexpected exit." :
                                          "Planned duration: \(elapsedDescription(record.plannedSeconds))")
                            }
                            .monospacedDigit()
                            .font(.system(size: 13))
                            .lineLimit(1)
                            .frame(height: 29)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.trailing, 6)
                }
            }
        }
        .padding(24)
        .frame(width: 490, height: 500)
        .alert("Clear \(recentCount)?", isPresented: $showingClearRecentAlert) {
            Button("Clear \(recentCount)", role: .destructive) {
                guard recentIDs == entries.map(\.id) else {
                    historyChanged = true
                    return
                }
                timer.clearHistory()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Remove \(recentCount) from history and future CSV exports. Older sessions may appear here. All-time totals will stay the same.")
        }
        .alert("Recent sessions changed", isPresented: $historyChanged) {
            Button("OK") { }
        } message: {
            Text("Nothing was deleted. Review the latest sessions and try again.")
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
            exported = false
            exporting = true
            Task {
                do {
                    try await timer.exportCSV(to: url)
                    exported = true
                    try? await Task.sleep(for: .seconds(1.5))
                    exported = false
                } catch {
                    exportError = "Check the destination and try again. Error \((error as NSError).code)."
                }
                exporting = false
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
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }
}
