import SwiftUI

struct MonologueIndicator: View {
    let duration: TimeInterval
    let threshold: TimeInterval
    let isMonologuing: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text(formattedDuration)
                .font(.system(size: 36, weight: .medium, design: .monospaced))
                .foregroundStyle(durationColor)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.quaternary)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(progressColor)
                        .frame(width: geometry.size.width * progress)
                        .animation(.easeInOut(duration: 0.3), value: progress)
                }
            }
            .frame(height: 8)

            if isMonologuing {
                Text("You've been talking for a while")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private var progress: CGFloat {
        guard threshold > 0 else { return 0 }
        return min(1.0, CGFloat(duration / threshold))
    }

    private var progressColor: Color {
        if progress < 0.5 { return .green }
        if progress < 0.8 { return .yellow }
        return .red
    }

    private var durationColor: Color {
        isMonologuing ? .red : .primary
    }

    private var formattedDuration: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
