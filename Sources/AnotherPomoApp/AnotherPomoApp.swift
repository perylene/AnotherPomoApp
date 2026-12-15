import SwiftUI

@main
struct AnotherPomoApp: App {
    @StateObject private var timer = PomodoroTimer(historyURL: SessionStore.location)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("AnotherPomoApp", id: "main") {
            MainWindowRoot(timer: timer, appDelegate: appDelegate)
        }
        .defaultSize(width: WindowConfigurator.contentSize.width, height: WindowConfigurator.contentSize.height)
        .windowResizability(.contentSize)
    }
}

private struct MainWindowRoot: View {
    @Environment(\.openWindow) private var openWindow

    let timer: PomodoroTimer
    let appDelegate: AppDelegate

    var body: some View {
        ContentView()
            .environment(\.locale, Locale(identifier: "en_US"))
            .environmentObject(timer)
            .background(WindowConfigurator())
            .frame(width: WindowConfigurator.contentSize.width, height: WindowConfigurator.contentSize.height)
            .onAppear {
                appDelegate.configure(timer: timer)
                appDelegate.openMainWindow = { openWindow(id: "main") }
            }
    }
}
