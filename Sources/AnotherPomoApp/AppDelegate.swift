import AppKit
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var openMainWindow: (() -> Void)?

    private var statusItem: NSStatusItem?
    private var statusSubscription: AnyCancellable?
    private weak var timer: PomodoroTimer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.stop(quitting: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func configure(timer: PomodoroTimer) {
        self.timer = timer
        guard statusItem == nil else { return }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = item.button else { return }

        button.target = self
        button.action = #selector(openAppFromStatusBar)
        button.sendAction(on: [.leftMouseUp])
        button.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        statusItem = item
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(refreshAfterWake), name: NSWorkspace.didWakeNotification, object: nil
        )

        statusSubscription = timer.$isRunning
            .combineLatest(timer.$remainingSeconds, timer.$didFinish)
            .receive(on: RunLoop.main)
            .sink { [weak self, weak timer] isRunning, remainingSeconds, didFinish in
                guard let self, let timer else { return }
                self.updateStatusItem(
                    isRunning: isRunning,
                    remainingSeconds: remainingSeconds,
                    didFinish: didFinish,
                    timer: timer
                )
            }
    }

    private func updateStatusItem(
        isRunning: Bool,
        remainingSeconds: Int,
        didFinish: Bool,
        timer: PomodoroTimer
    ) {
        guard let button = statusItem?.button else { return }

        if isRunning || didFinish {
            button.image = nil
            button.title = isRunning ? timer.formatted(remainingSeconds) : "Done"
            button.imagePosition = .noImage
            statusItem?.length = statusItemWidth(for: button.title, font: button.font)
        } else {
            button.image = NSImage(systemSymbolName: "timer", accessibilityDescription: "Open AnotherPomoApp")
            button.title = ""
            button.imagePosition = .imageOnly
            statusItem?.length = NSStatusItem.squareLength
        }
    }

    private func statusItemWidth(for title: String, font: NSFont?) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [.font: font ?? .menuBarFont(ofSize: 13)]
        let titleWidth = (title as NSString).size(withAttributes: attributes).width
        return ceil(titleWidth + 8)
    }

    @objc private func openAppFromStatusBar() {
        showMainWindow()
    }

    @objc private func refreshAfterWake(_ notification: Notification) {
        timer?.tick(.now)
    }

    private var mainWindow: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue == "pomo-main-window" }
    }

    private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        let isReopeningClosedWindow = mainWindow == nil
        if isReopeningClosedWindow {
            openMainWindow?()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.bringMainWindowForward(retriesRemaining: 3)
        }
    }

    private func bringMainWindowForward(retriesRemaining: Int = 0) {
        guard let window = mainWindow else {
            guard retriesRemaining > 0 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                self?.bringMainWindowForward(retriesRemaining: retriesRemaining - 1)
            }
            return
        }
        window.level = .floating
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        timer?.acknowledgeCompletion()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            window.level = .normal
        }
    }

}
