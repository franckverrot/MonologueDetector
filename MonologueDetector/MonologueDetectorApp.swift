import SwiftUI

@main
struct MonologueDetectorApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            StatusBarView(appState: appState)
        } label: {
            menuBarImage
                .onChange(of: appState.menuBarPhase) {
                    appState.updateBlinkTimer()
                    appState.updateOverlay()
                }
                .onChange(of: appState.monologueTracker.currentMonologueDuration) {
                    appState.updateOverlay()
                }
        }
        .menuBarExtraStyle(.window)
    }

    private var menuBarImage: some View {
        let phase = appState.menuBarPhase
        let effectiveColor: NSColor = if phase == .critical && !appState.blinkOn {
            .systemRed.withAlphaComponent(0.3)
        } else {
            phase.color
        }

        let symbol = NSImage(
            systemSymbolName: phase.symbolName,
            accessibilityDescription: "Monologue Detector"
        )!
        let config = NSImage.SymbolConfiguration(paletteColors: [effectiveColor])
        let colored = symbol.withSymbolConfiguration(config)!
        colored.isTemplate = false

        return Image(nsImage: colored)
    }
}
