import SwiftUI

/// A message that has just left the composer.
struct SentLetter: Identifiable, Equatable {
    let id = UUID()
    let subject: String
}

/// The sent message dropping into an envelope, which closes and flies off.
struct SentLetterFlight: View {
    fileprivate struct Pose {
        /// 1 below the resting place, 0 at rest.
        var rise = 1.0
        var opacity = 0.0
        /// How far the letter still hangs above the pocket.
        var letter = 1.0
        /// -1 with the flap open behind the letter, 1 closed over it.
        var flap = -1.0
        var seal = 0.0
        var squash = 0.0
        /// Progress along the way out.
        var away = 0.0
        /// The step back before leaving.
        var windUp = 0.0
    }

    static let duration = 1.1
    fileprivate nonisolated static let size = CGSize(width: 210, height: 136)

    @State private var hasStarted = false

    let letter: SentLetter

    var body: some View {
        GeometryReader { proxy in
            envelope(in: proxy.size)
                .position(x: proxy.size.width / 2, y: proxy.size.height * 0.45)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { hasStarted = true }
    }

    private func envelope(in space: CGSize) -> some View {
        Color.clear
            .frame(width: Self.size.width, height: Self.size.height)
            .keyframeAnimator(initialValue: Pose(), trigger: hasStarted) { base, pose in
                base
                    .overlay { Artwork(pose: pose, letter: letter) }
                    .scaleEffect(x: 1 + pose.squash * 0.04, y: 1 - pose.squash * 0.05)
                    .scaleEffect((1 - 0.3 * pose.rise) * (1 - 0.55 * pose.away))
                    .rotationEffect(.degrees(-9 * pose.windUp + 24 * pose.away))
                    .offset(
                        x: -26 * pose.windUp + (space.width / 2 + Self.size.width) * pose.away,
                        // Climbs faster the further it goes, so the path curves up and away.
                        y: 220 * pose.rise + 28 * pose.windUp - space.height * 0.55 * pose.away * pose.away
                    )
                    .opacity(pose.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: 0.056)
                    LinearKeyframe(1, duration: 0.084)
                }
                KeyframeTrack(\.rise) {
                    LinearKeyframe(1, duration: 0.056)
                    SpringKeyframe(0, duration: 0.294, spring: Spring(duration: 0.252, bounce: 0.2))
                }
                KeyframeTrack(\.letter) {
                    LinearKeyframe(1, duration: 0.28)
                    CubicKeyframe(0, duration: 0.14)
                }
                KeyframeTrack(\.flap) {
                    LinearKeyframe(-1, duration: 0.392)
                    CubicKeyframe(1, duration: 0.119)
                }
                KeyframeTrack(\.squash) {
                    LinearKeyframe(0, duration: 0.448)
                    CubicKeyframe(1, duration: 0.063)
                    CubicKeyframe(0, duration: 0.084)
                }
                KeyframeTrack(\.seal) {
                    LinearKeyframe(0, duration: 0.49)
                    SpringKeyframe(1, duration: 0.14, spring: Spring(duration: 0.14, bounce: 0.35))
                }
                KeyframeTrack(\.windUp) {
                    LinearKeyframe(0, duration: 0.602)
                    CubicKeyframe(1, duration: 0.112)
                    CubicKeyframe(0, duration: 0.14)
                }
                KeyframeTrack(\.away) {
                    LinearKeyframe(0, duration: 0.7)
                    CubicKeyframe(1, duration: 0.315, startVelocity: 0, endVelocity: 3.4)
                }
            }
    }
}

private struct Artwork: View {
    let pose: SentLetterFlight.Pose
    let letter: SentLetter

    var body: some View {
        ZStack(alignment: .top) {
            // The open flap stands behind the letter.
            if pose.flap < 0 { flap(pose.flap) }
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.envelopeInside)
            paper
                .offset(y: 8 - 118 * pose.letter)
            EnvelopePocket()
                .fill(Palette.envelope)
                .shadow(color: .black.opacity(0.2), radius: 12, y: 8)
            EnvelopeFolds()
                .stroke(Palette.envelopeInside, lineWidth: 1.5)
            if pose.flap >= 0 { flap(pose.flap) }
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Palette.warmFill)
                .frame(width: 16, height: 16)
                .rotationEffect(.degrees(45))
                .scaleEffect(2.4 - 1.4 * pose.seal)
                .opacity(min(pose.seal * 2, 1))
                .offset(y: 68)
        }
        .frame(width: SentLetterFlight.size.width, height: SentLetterFlight.size.height)
    }

    private func flap(_ fold: Double) -> some View {
        SealedFlap()
            .fill(fold < 0 ? Palette.envelopeInside : Palette.envelopeFlap)
            .frame(width: SentLetterFlight.size.width - 6, height: 84)
            .scaleEffect(y: fold, anchor: .top)
            .offset(y: 4)
    }

    private var paper: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(letter.subject)
                .font(.system(size: 15, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.label)
                .lineLimit(1)
            ForEach([1.0, 0.86, 0.6], id: \.self) { share in
                Capsule()
                    .fill(Palette.separator)
                    .frame(width: 154 * share, height: 5)
            }
        }
        .padding(15)
        .frame(width: 184, height: 118, alignment: .topLeading)
        .background(Palette.surface, in: .rect(cornerRadius: 10, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }
}

/// The front of the envelope, cut to a V at the top.
private struct EnvelopePocket: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = 14.0
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + 10))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.minY + 82))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + 10))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.midX, y: rect.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.midY), radius: radius)
        path.closeSubpath()
        return path
    }
}

private struct EnvelopeFolds: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 5, y: rect.maxY - 5))
        path.addLine(to: CGPoint(x: rect.midX - 23, y: rect.minY + 68))
        path.move(to: CGPoint(x: rect.maxX - 5, y: rect.maxY - 5))
        path.addLine(to: CGPoint(x: rect.midX + 23, y: rect.minY + 68))
        return path
    }
}

private struct SealedFlap: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 6, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - 6, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - 1, y: rect.minY + 9), control: CGPoint(x: rect.maxX + 3, y: rect.minY + 3))
        path.addLine(to: CGPoint(x: rect.midX + 8, y: rect.maxY - 6))
        path.addQuadCurve(to: CGPoint(x: rect.midX - 8, y: rect.maxY - 6), control: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + 1, y: rect.minY + 9))
        path.addQuadCurve(to: CGPoint(x: rect.minX + 6, y: rect.minY), control: CGPoint(x: rect.minX - 3, y: rect.minY + 3))
        path.closeSubpath()
        return path
    }
}

#Preview {
    SentLetterFlight(letter: SentLetter(subject: "Re: Lease renewal"))
        .background(Palette.background)
}
