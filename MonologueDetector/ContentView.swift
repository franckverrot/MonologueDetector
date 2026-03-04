import SwiftUI

struct AudioLevelView: View {
    let level: Float

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(.quaternary)

                RoundedRectangle(cornerRadius: 4)
                    .fill(barColor)
                    .frame(width: max(0, geometry.size.width * CGFloat(normalizedLevel)))
                    .animation(.easeOut(duration: 0.05), value: level)
            }
        }
    }

    private var normalizedLevel: Float {
        min(1.0, level * 10)
    }

    private var barColor: Color {
        if normalizedLevel < 0.3 { return .green }
        if normalizedLevel < 0.7 { return .yellow }
        return .red
    }
}
