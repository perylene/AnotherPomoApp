import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.dismiss) private var dismiss
    @State private var presets: [Preset] = []
    @State private var closeWindowOnStart = true
    @State private var playSoundOnCompletion = false
    @State private var longBreak = LongBreakSettings()
    @State private var switching = ModeSwitching()
    @State private var launchAtLogin = false
    @State private var originalLoginSetting = false
    @State private var loginError: String?
    @State private var needsApproval = false

    private var hasInvalidDuration: Bool {
        presets.contains { $0.minutes < 1 } || (longBreak.enabled && !longBreak.isValid)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Settings")
                .font(.system(size: 24, weight: .bold, design: .rounded))

            VStack(spacing: 12) {
                ForEach($presets) { $preset in
                    HStack {
                        Text(preset.name)
                            .fontWeight(.medium)
                            .frame(width: 60, alignment: .leading)
                        DurationPicker(totalMinutes: $preset.minutes)
                    }
                }
            }
            .padding(14)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $switching.enabled) {
                    settingLabel("Auto-switch modes", "Switch between Focus and Break when a timer ends.")
                }
                if switching.enabled {
                    VStack(alignment: .leading, spacing: 5) {
                        Picker("Next timer", selection: $switching.automaticStart) {
                            Text("Manual").tag(false)
                            Text("Automatic").tag(true)
                        }
                        .pickerStyle(.segmented)
                        Text(switching.automaticStart
                             ? "Timers repeat until you press Stop."
                             : "Start each timer when you’re ready.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.leading, 14)
                }
                Toggle(isOn: $longBreak.enabled) {
                    settingLabel("Long breaks", "Take a longer break after a set number of Focus sessions.")
                }
                if longBreak.enabled {
                    VStack(spacing: 10) {
                        Stepper(value: $longBreak.interval, in: 1...12) {
                            Text(longBreak.interval == 1 ? "After each focus session" :
                                "After every \(longBreak.interval) focus sessions")
                        }
                        DurationPicker(totalMinutes: $longBreak.minutes)
                    }
                    .padding(12)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
                Toggle(isOn: $closeWindowOnStart) {
                    settingLabel("Close window on start", "Hide the window when you start a timer.")
                }
                HStack(spacing: 10) {
                    Text("Play sound on completion")
                    Spacer()
                    Button {
                        timer.playCompletionSound()
                    } label: {
                        Image(systemName: "speaker.wave.2")
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.borderless)
                    .help("Preview sound")
                    .accessibilityLabel("Preview sound")
                    Toggle("Play sound on completion", isOn: $playSoundOnCompletion)
                        .labelsHidden()
                }
                Toggle(isOn: $launchAtLogin) {
                    Text("Launch at login")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if needsApproval && launchAtLogin {
                    Button("Allow in System Settings…") {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }
            .toggleStyle(.switch)

            Spacer()
            HStack {
                if hasInvalidDuration {
                    Text("Minimum duration is 1 min.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    guard saveLoginSetting() else { return }
                    timer.updatePresets(presets)
                    timer.updateSwitching(switching)
                    if !longBreak.enabled && !longBreak.isValid {
                        longBreak.minutes = timer.longBreakSettings.minutes
                    }
                    timer.updateLongBreakSettings(longBreak)
                    timer.updateCloseWindowOnStart(closeWindowOnStart)
                    timer.updatePlaySoundOnCompletion(playSoundOnCompletion)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(hasInvalidDuration)
            }
            Text("AnotherPomoApp © \(String(Calendar.current.component(.year, from: Date()))) · Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .offset(y: 8)
        }
        .padding(28)
        .frame(width: 410)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            presets = timer.presets
            switching = timer.switching
            longBreak = timer.longBreakSettings
            closeWindowOnStart = timer.closeWindowOnStart
            playSoundOnCompletion = timer.playSoundOnCompletion
            let status = SMAppService.mainApp.status
            needsApproval = status == .requiresApproval
            originalLoginSetting = status == .enabled || needsApproval
            launchAtLogin = originalLoginSetting
        }
        .alert("Couldn’t update Launch at login", isPresented: Binding(
            get: { loginError != nil },
            set: { if !$0 { loginError = nil } }
        )) {
            Button("OK") { loginError = nil }
        } message: {
            Text(loginError ?? "")
        }
    }

    private func settingLabel(_ title: String, _ description: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func saveLoginSetting() -> Bool {
        guard launchAtLogin != originalLoginSetting else { return true }
        let service = SMAppService.mainApp
        do {
            if launchAtLogin {
                try service.register()
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                }
            } else {
                try service.unregister()
            }
            return true
        } catch {
            loginError = "Check Login Items in System Settings and try again. Error \((error as NSError).code)."
            return false
        }
    }
}

private struct DurationPicker: View {
    @Binding var totalMinutes: Int

    private var hours: Binding<Int> {
        Binding(
            get: { totalMinutes / 60 },
            set: { totalMinutes = ($0 * 60) + (totalMinutes % 60) }
        )
    }

    private var minutes: Binding<Int> {
        Binding(
            get: { totalMinutes % 60 },
            set: { totalMinutes = ((totalMinutes / 60) * 60) + $0 }
        )
    }

    var body: some View {
        HStack(spacing: 12) {
            Picker("Hours", selection: hours) {
                ForEach(0...12, id: \.self) { hour in
                    Text("\(hour) hr").tag(hour)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity)

            Picker("Minutes", selection: minutes) {
                ForEach(0..<60, id: \.self) { minute in
                    Text(String(format: "%02d min", minute)).tag(minute)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity)
        }
        .labelsHidden()
        .font(.body.monospacedDigit())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Duration")
    }
}
