import SwiftUI

struct StatusBarView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: 16) {
            // Status header
            HStack {
                Image(systemName: appState.isMonitoring ? "mic.fill" : "mic.slash")
                    .foregroundStyle(statusColor)
                Text(appState.isMonitoring ? "Monitoring" : "Stopped")
                    .font(.headline)
                Spacer()
            }

            if appState.isMonitoring {
                MonologueIndicator(
                    duration: appState.monologueTracker.currentMonologueDuration,
                    threshold: appState.monologueTracker.threshold,
                    isMonologuing: appState.monologueTracker.isMonologuing
                )

                AudioLevelView(level: appState.audioCaptureManager.currentLevel)
                    .frame(height: 12)
            }

            if appState.vadProcessor.isLoading {
                if let progress = appState.vadProcessor.downloadProgress {
                    VStack(spacing: 4) {
                        ProgressView(value: progress)
                            .progressViewStyle(.linear)
                        Text("Downloading model… \(Int(progress * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Loading model…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let error = appState.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Divider()

            // Controls
            Toggle(appState.isMonitoring ? "Stop monitoring" : "Start monitoring",
                   isOn: Binding(
                    get: { appState.isMonitoring },
                    set: { newValue in
                        if newValue {
                            appState.startMonitoring()
                        } else {
                            appState.stopMonitoring()
                        }
                    }
                   ))
            .toggleStyle(.switch)
            .disabled(appState.vadProcessor.isLoading)

            Divider()

            SettingsView(
                threshold: Binding(
                    get: { appState.monologueTracker.threshold },
                    set: { appState.monologueTracker.threshold = $0 }
                ),
                gracePeriod: Binding(
                    get: { appState.monologueTracker.gracePeriod },
                    set: { appState.monologueTracker.gracePeriod = $0 }
                ),
                overlayEnabled: Binding(
                    get: { appState.overlayEnabled },
                    set: { appState.overlayEnabled = $0 }
                )
            )

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding()
        .frame(width: 280)
    }

    private var statusColor: Color {
        appState.menuBarPhase.swiftUIColor
    }
}
