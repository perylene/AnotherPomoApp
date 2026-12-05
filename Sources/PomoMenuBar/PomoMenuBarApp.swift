import SwiftUI

@main
struct PomoMenuBarApp: App {
    @StateObject private var timer = PomodoroTimer()

    var body: some Scene {
        WindowGroup("Pomo", id: "main") {
            ContentView()
                .environmentObject(timer)
                .frame(minWidth: 530, minHeight: 430)
        }
        .defaultSize(width: 560, height: 500)

        MenuBarExtra {
            MenuBarView()
                .environmentObject(timer)
        } label: {
            Label(timer.menuBarTitle, systemImage: timer.isRunning ? "timer" : "clock")
        }
        .menuBarExtraStyle(.window)
    }
}
