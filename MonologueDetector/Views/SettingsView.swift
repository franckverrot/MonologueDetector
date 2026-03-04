import SwiftUI

struct SettingsView: View {
    @Binding var threshold: TimeInterval
    @Binding var gracePeriod: TimeInterval

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Settings")
                .font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text("Monologue threshold: \(Int(threshold))s")
                    .font(.caption)
                Slider(value: $threshold, in: 10...120, step: 5)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Grace period: \(Int(gracePeriod))s")
                    .font(.caption)
                Slider(value: $gracePeriod, in: 1...15, step: 1)
            }
        }
    }
}
