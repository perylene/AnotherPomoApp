import AppKit
import SwiftUI

struct WindowConfigurator: NSViewRepresentable {
    static let contentSize = NSSize(width: 440, height: 320)
    func makeNSView(context: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            if window.identifier?.rawValue == "pomo-main-window",
               !window.styleMask.contains(.resizable),
               window.contentMinSize == Self.contentSize,
               window.contentMaxSize == Self.contentSize { return }
            configure(window)
        }
    }

    private func configure(_ window: NSWindow) {
        window.identifier = NSUserInterfaceItemIdentifier("pomo-main-window")
        Self.lockSize(of: window)
    }

    static func lockSize(of window: NSWindow) {
        let fixedSize = contentSize
        window.styleMask.remove([.resizable, .fullScreen])
        window.collectionBehavior = [.managed, .fullScreenNone]
        window.contentMinSize = fixedSize
        window.contentMaxSize = fixedSize
        let fixedFrameSize = window.frameRect(forContentRect: NSRect(origin: .zero, size: fixedSize)).size
        window.minSize = fixedFrameSize
        window.maxSize = fixedFrameSize
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isEnabled = false
    }
}
