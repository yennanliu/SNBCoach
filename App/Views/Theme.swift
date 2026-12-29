import RideAnalysis
import SwiftUI

/// Colours with a fixed meaning. They are drawn on video, so they do not change in dark mode.
extension Color {
    static let skeleton = Color(red: 1, green: 0.82, blue: 0.1)
    static let adjust = Color(red: 0.88, green: 0.13, blue: 0.2)
    static let good = Color(red: 0.05, green: 0.55, blue: 0.3)
}

extension Color {
    /// For less important text. Darker than the system's secondary grey, to stay readable in bright sun.
    static let quiet = Color.primary.opacity(0.7)
}

extension Moment {
    var color: Color { rule.isStrength ? .good : .adjust }
}

/// The one main action on a screen.
struct MainButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }
}

/// The number that links a mark on the video, its caption, its card and its place on the timeline.
struct MomentBadge: View {
    let moment: Moment
    @ScaledMetric(relativeTo: .subheadline) private var size = 24.0

    var body: some View {
        Group {
            if moment.rule.isStrength {
                Image(systemName: "checkmark")
            } else {
                Text(verbatim: "\(moment.number)")
            }
        }
        .font(.system(size: size * 0.58, weight: .bold, design: .rounded))
        .foregroundStyle(.white)
        .frame(width: size, height: size)
        .background(moment.color, in: Circle())
        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
        .accessibilityHidden(true)
    }
}

func clock(_ time: TimeInterval) -> String {
    let seconds = Int(time)
    return String(format: "%d:%02d", seconds / 60, seconds % 60)
}
