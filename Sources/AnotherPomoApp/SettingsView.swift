import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.dismiss) private var dismiss
    @State private var presets: [Preset] = []
    @State private var closeWindowOnStart = true
    @State private var playSoundOnCompletion = false
    @State private var longBreak = LongBreakSettings()
    @State private var behavior = EndBehavior.wait
    @State private var launchAtLogin = false
    @State private var originalLoginSetting = false
    @State private var loginError: String?
    @State private var needsApproval = false

    private var hasInvalidDuration: Bool {
        presets.contains { $0.minutes < 1 } || (longBreak.enabled && !longBreak.isValid)
    }

    private var hasChanges: Bool {
        presets.map(\.minutes) != timer.presets.map(\.minutes) ||
        longBreak != timer.longBreakSettings || behavior != EndBehavior(timer.switching) ||
        closeWindowOnStart != timer.closeWindowOnStart ||
        playSoundOnCompletion != timer.playSoundOnCompletion || launchAtLogin != originalLoginSetting
    }

    private var breakHint: String {
        let interval = longBreak.interval == 1 ? "each focus session" : "every \(longBreak.interval) focus sessions"
        return "Take a \(longBreak.minutes)-minute break after \(interval)."
    }

    private func durationError(_ name: String) -> some View {
        Text("Set \(name) to at least 1 minute.")
            .font(.caption)
            .foregroundStyle(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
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
                    if preset.minutes == 0 { durationError(preset.name) }
                }
            }
            .padding(14)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("When a timer ends").fontWeight(.medium)
                    Picker("When a timer ends", selection: $behavior) {
                        ForEach(EndBehavior.allCases, id: \.self) { value in
                            Text(value.rawValue).tag(value)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(behavior.description).font(.caption).foregroundStyle(.secondary)
                }

                Toggle(isOn: $longBreak.enabled) {
                    settingLabel("Long breaks", longBreak.isValid ? breakHint : "Choose a long break duration.")
                }
                if longBreak.enabled {
                    VStack(spacing: 10) {
                        Stepper(value: $longBreak.interval, in: 1...12) {
                            Text(longBreak.interval == 1 ? "After each focus session" :
                                "After every \(longBreak.interval) focus sessions")
                        }
                        DurationPicker(totalMinutes: $longBreak.minutes)
                        if !longBreak.isValid { durationError("Long Break") }
                    }
                    .padding(12)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
                Toggle(isOn: $closeWindowOnStart) {
                    settingLabel("Hide window on start", "The countdown stays in the menu bar.")
                }
                HStack(spacing: 10) {
                    Text("Play sound on completion")
                    Spacer()
                    Button {
                        timer.playCompletionSound()
                    } label: {
                        Label("Preview", systemImage: "play.fill").font(.caption)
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

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    guard saveLoginSetting() else { return }
                    timer.updatePresets(presets)
                    timer.updateSwitching(behavior.switching)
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
                .disabled(hasInvalidDuration || !hasChanges)
            }
            Text("AnotherPomoApp © \(String(Calendar.current.component(.year, from: Date()))) · Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1")")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 10)
        }
        .padding([.horizontal, .top], 24)
        .padding(.bottom, 14)
        .frame(width: 410)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            presets = timer.presets
            behavior = EndBehavior(timer.switching)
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
