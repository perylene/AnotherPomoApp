import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.dismiss) private var dismiss
    @State private var presets: [Preset] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Настройки")
                .font(.system(size: 24, weight: .bold, design: .rounded))

            Text("Два режима всегда под рукой. Значения от 1 до 180 минут.")
                .foregroundStyle(.secondary)

            ForEach($presets) { $preset in
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Название", text: $preset.name)
                        .textFieldStyle(.roundedBorder)
                    Stepper(value: $preset.minutes, in: 1...180) {
                        Text("\(preset.minutes) мин")
                            .monospacedDigit()
                    }
                }
                .padding(14)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            Spacer()
            HStack {
                Spacer()
                Button("Отмена") { dismiss() }
                Button("Сохранить") {
                    timer.updatePresets(presets)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(28)
        .frame(width: 410, height: 380)
        .onAppear { presets = timer.presets }
    }
}
