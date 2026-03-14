import SwiftUI

struct SettingsView: View {
    @Binding var threshold: TimeInterval
    @Binding var gracePeriod: TimeInterval
    @Binding var overlayEnabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Settings")
                .font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text("Monologue threshold: \(Int(threshold))s")
                    .font(.caption)
                Slider(value: $threshold, in: 10...60, step: 5)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Grace period: \(Int(gracePeriod))s")
                    .font(.caption)
                Slider(value: $gracePeriod, in: 1...10, step: 1)
            }

            Toggle("Show screen overlay", isOn: $overlayEnabled)
                .toggleStyle(.switch)
                .font(.caption)
        }
    }
}
