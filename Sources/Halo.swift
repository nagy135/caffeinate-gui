import SwiftUI

struct HaloCountdown {
    let label: String
    let fraction: Double

    init(_ interval: ClosedRange<Date>, at date: Date) {
        let remaining = max(0, interval.upperBound.timeIntervalSince(date))
        let duration = interval.upperBound.timeIntervalSince(interval.lowerBound)
        fraction = duration > 0 ? min(1, remaining / duration) : 0

        // Round up so a running session never shows zero minutes.
        let seconds = Int(ceil(remaining))
        let minutes = (seconds + 59) / 60
        if seconds < 60 {
            label = "\(seconds)s"
        } else if minutes < 60 {
            label = "\(minutes)m"
        } else {
            label = String(format: "%d:%02d", minutes / 60, minutes % 60)
        }
    }
}

struct Halo: View {
    let countdown: ClosedRange<Date>?
    let expand: () -> Void

    static func size(for countdown: ClosedRange<Date>?) -> CGSize {
        let diameter: CGFloat = countdown == nil ? 26 : 46
        return CGSize(width: diameter, height: diameter)
    }

    var body: some View {
        Button(action: expand) {
            if let countdown {
                TimelineView(.periodic(from: countdown.lowerBound, by: 1)) { context in
                    dial(HaloCountdown(countdown, at: context.date))
                }
            } else {
                dial(nil)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Expand Caffeinate")
        .help("Show the Caffeinate card")
    }

    private func dial(_ time: HaloCountdown?) -> some View {
        let size = Self.size(for: countdown)
        let stroke = StrokeStyle(lineWidth: time == nil ? 2 : 2.5, lineCap: .round)
        return ZStack {
            Circle().stroke(.secondary.opacity(0.35), style: stroke)
            Circle()
                .trim(from: 0, to: time?.fraction ?? 1)
                .stroke(.orange, style: stroke)
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: time == nil ? 10 : 13, weight: .medium))
                if let time {
                    Text(time.label)
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: 30)
                }
            }
        }
        .padding(time == nil ? 3 : 3.5)
        .frame(width: size.width, height: size.height)
        .background(.regularMaterial, in: Circle())
        .overlay(Circle().strokeBorder(.primary.opacity(0.1)))
        .contentShape(Circle())
        .accessibilityValue(time.map { "\($0.label) remaining" } ?? "Unlimited")
    }
}
