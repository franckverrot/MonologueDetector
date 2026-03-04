import AppKit
import SwiftUI

final class OverlayWindowController {
    private var panels: [NSPanel] = []
    private var screenObserver: Any?

    var intensity: Double? {
        didSet {
            if let intensity {
                showOrUpdate(intensity: intensity)
            } else {
                hidePanels()
            }
        }
    }

    init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, let intensity = self.intensity else { return }
            self.rebuildPanels()
            self.showOrUpdate(intensity: intensity)
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        hidePanels()
    }

    private func showOrUpdate(intensity: Double) {
        if panels.isEmpty {
            rebuildPanels()
        }

        for panel in panels {
            guard let hostingView = panel.contentView as? NSHostingView<OverlayView> else { continue }
            hostingView.rootView = OverlayView(intensity: intensity)
            panel.orderFrontRegardless()
        }
    }

    private func hidePanels() {
        for panel in panels {
            panel.orderOut(nil)
        }
        panels.removeAll()
    }

    private func rebuildPanels() {
        hidePanels()

        for screen in NSScreen.screens {
            let panel = makePanel(for: screen)
            panels.append(panel)
        }
    }

    private func makePanel(for screen: NSScreen) -> NSPanel {
        let panel = NSPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver
        panel.ignoresMouseEvents = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]

        let hostingView = NSHostingView(rootView: OverlayView(intensity: 0))
        hostingView.frame = panel.contentRect(forFrameRect: panel.frame)
        panel.contentView = hostingView

        return panel
    }
}
