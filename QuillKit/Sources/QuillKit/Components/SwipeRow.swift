import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// One action revealed behind a swiped row. The first item on a side is the one a full swipe runs.
struct SwipeItem: Identifiable {
    let title: String
    let symbol: String
    let tint: Color
    /// Whether running it takes the row out of the list, so a full swipe slides the row away.
    let removesRow: Bool
    let action: () -> Void

    var id: String { title }
}

extension View {
    /// Closes an open swipe row as soon as the list starts scrolling.
    func closesSwipeRowsOnScroll() -> some View {
        onScrollPhaseChange { _, phase in
            if phase == .interacting, SwipeCoordinator.shared.openID != nil {
                SwipeCoordinator.shared.openID = nil
            }
        }
    }
}

/// Keeps a single row open at a time, and closes it when the list scrolls.
@MainActor @Observable
final class SwipeCoordinator {
    static let shared = SwipeCoordinator()
    var openID: String?
}

extension View {
    /// Swipe actions with a pill that follows the finger, or two fingers on a Mac trackpad. The modifier owns the row's insets, so the
    /// row slides across the whole cell and the pill fills exactly the space it leaves behind.
    func swipeRow(
        id: String,
        insets: EdgeInsets,
        isEnabled: Bool = true,
        leading: [SwipeItem],
        trailing: [SwipeItem]
    ) -> some View {
        modifier(SwipeRowModifier(id: id, insets: insets, isEnabled: isEnabled, leading: leading, trailing: trailing))
    }

}

private struct SwipeRowModifier: ViewModifier {
    let id: String
    let insets: EdgeInsets
    let isEnabled: Bool
    let leading: [SwipeItem]
    let trailing: [SwipeItem]

    @State private var offset: CGFloat = 0
    /// 0 while the actions share the space, 1 once the first one has taken it all.
    @State private var arm = ArmMotion()
    /// Re-renders the pills once the merge has settled, so their clock stops.
    @State private var armSettled = 0
    @State private var isArmed = false
    /// Ticks only when the finger crosses the line, so settling and committing stay silent.
    @State private var crossings = 0
    @State private var startOffset: CGFloat = 0
    /// Where the finger has dragged the row. `offset` chases it through a tight spring, so a fast
    /// flick glides over a few frames instead of jumping.
    @State private var finger: CGFloat = 0
    @State private var isDragging = false
    @State private var isCommitting = false
    @State private var width: CGFloat = 0
    /// The row's natural height, kept from before it starts collapsing.
    @State private var height: CGFloat = 0
    /// 0 normally; 1 once a removed row has folded its height away after sliding off.
    @State private var collapse: CGFloat = 0

    private var coordinator: SwipeCoordinator { .shared }

    func body(content: Content) -> some View {
        content
            .padding(insets)
            .overlay {
                if offset != 0 && !isDragging {
                    Color.clear
                        .contentShape(.rect)
                        .onTapGesture { settle(to: 0) }
                }
            }
            .offset(x: offset)
            .background {
                SwipeActionsLayer(
                    offset: offset,
                    collapse: collapse,
                    arm: arm,
                    armSettled: armSettled,
                    armDistance: armDistance(items(for: offset).count),
                    leading: leading,
                    trailing: trailing,
                    onTap: tap
                )
            }
            .clipShape(.rect)
            .task(id: arm) {
                try? await Task.sleep(for: .seconds(ArmMotion.settleTime))
                armSettled &+= 1
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                width = size.width
                if collapse == 0 { height = size.height }
            }
            // A removed row folds its height away itself, with the pill shrinking in the middle, so
            // the rows below close the gap smoothly instead of the list cutting the row out.
            .frame(height: collapse > 0 ? max(height * (1 - collapse), 0) : nil)
            .clipped()
            .swipeGesture(isEnabled: isEnabled, onBegan: began, onChanged: changed, onEnded: ended)
            .sensoryFeedback(trigger: crossings) { _, _ in
                #if os(iOS)
                isArmed ? .impact(weight: .medium, intensity: 0.9) : .impact(weight: .light, intensity: 0.6)
                #else
                isArmed ? .levelChange : nil
                #endif
            }
            .onChange(of: coordinator.openID) { _, open in
                if open != id, offset != 0, !isDragging, !isCommitting {
                    settle(to: 0)
                }
            }
            .onChange(of: isEnabled) { _, enabled in
                if !enabled, offset != 0 { settle(to: 0) }
            }
            .accessibilityActions {
                ForEach(accessibilityItems) { item in
                    Button(item.title, action: item.action)
                }
            }
            .listRowInsets(EdgeInsets())
    }

    private var accessibilityItems: [SwipeItem] {
        var seen = Set<String>()
        return (trailing + leading).filter { seen.insert($0.id).inserted }
    }

    // MARK: Geometry

    private static let unit: CGFloat = 74

    private func items(for value: CGFloat) -> [SwipeItem] {
        value < 0 ? trailing : leading
    }

    /// How far the row rests when it stays open on its buttons.
    private func openWidth(_ count: Int) -> CGFloat {
        CGFloat(count) * Self.unit + SwipeActionsLayer.pad * CGFloat(count + 1)
    }

    /// Past this distance a release runs the first action.
    private func armDistance(_ count: Int) -> CGFloat {
        max(openWidth(count) + 56, width * 0.52)
    }

    /// The finger's position, with growing resistance past the row's width or toward a side
    /// that has nothing to reveal.
    private func resisted(_ raw: CGFloat) -> CGFloat {
        let sign: CGFloat = raw < 0 ? -1 : 1
        let distance = abs(raw)
        if items(for: raw).isEmpty {
            return sign * rubberBand(distance, limit: 28)
        }
        let limit = max(width, 1)
        guard distance > limit else { return raw }
        return sign * (limit + rubberBand(distance - limit, limit: 36))
    }

    private func rubberBand(_ distance: CGFloat, limit: CGFloat) -> CGFloat {
        limit * (1 - 1 / (distance / limit * 0.55 + 1))
    }

    // MARK: Gesture

    private func began() {
        isDragging = true
        startOffset = offset
        if coordinator.openID != id { coordinator.openID = id }
    }

    private func changed(_ translation: CGFloat) {
        guard !isCommitting else { return }
        let value = resisted(startOffset + translation)
        finger = value
        withAnimation(Self.follow) { offset = value }
        updateArm(for: value)
    }

    private func ended(_ velocity: CGFloat) {
        isDragging = false
        guard !isCommitting else { return }
        let side = items(for: finger)
        guard finger != 0, let first = side.first else {
            settle(to: 0)
            return
        }
        let sign: CGFloat = finger < 0 ? -1 : 1
        let outward = velocity * sign
        if isArmed && outward > -400 {
            commit(first, sign: sign)
            return
        }
        let open = openWidth(side.count)
        let projected = abs(finger) + outward * 0.15
        if projected > open * 0.6 && outward > -500 {
            settle(to: sign * open)
        } else {
            settle(to: 0)
        }
    }

    private func updateArm(for value: CGFloat) {
        let side = items(for: value)
        guard !side.isEmpty else {
            if isArmed { crossings += 1 }
            return setArmed(false)
        }
        let threshold = armDistance(side.count)
        let distance = abs(value)
        // A little hysteresis, so resting a finger on the line doesn't flicker.
        let armed = isArmed ? distance > threshold - 20 : distance > threshold
        if armed != isArmed { crossings += 1 }
        setArmed(armed)
    }

    private func setArmed(_ armed: Bool) {
        guard armed != isArmed else { return }
        isArmed = armed
        arm.retarget(armed ? 1 : 0)
    }

    // MARK: Motion

    /// How the row chases the finger: close behind on a slow drag, while a flick eases in and glides
    /// instead of jumping. Critically damped, so the row never wobbles around a resting finger.
    private static let follow = Animation.spring(response: 0.2, dampingFraction: 1)

    /// Springs merge with the one already running, so the row keeps the speed the finger gave it and
    /// eases to rest. Opening carries a touch past the buttons; closing never overshoots, so the row
    /// lands flush instead of bouncing through its edge and flashing the other side.
    private func settle(to target: CGFloat) {
        finger = target
        let spring: Animation = target == 0
            ? .spring(response: 0.36, dampingFraction: 1)
            : .spring(response: 0.42, dampingFraction: 0.82)
        withAnimation(spring) {
            offset = target
        }
        setArmed(false)
        if target == 0 {
            if coordinator.openID == id { coordinator.openID = nil }
        } else if coordinator.openID != id {
            coordinator.openID = id
        }
    }

    private func tap(_ item: SwipeItem) {
        commit(item, sign: offset < 0 ? -1 : 1)
    }

    private func commit(_ item: SwipeItem, sign: CGFloat) {
        guard item.removesRow else {
            item.action()
            settle(to: 0)
            return
        }
        isCommitting = true
        if !isArmed {
            arm.retarget(1)
        }
        let target = sign * (width + Spacing.xs)
        finger = target
        // Merges with the drag's spring, so the row leaves at the flick's speed.
        withAnimation(.spring(duration: 0.4, bounce: 0)) {
            offset = target
        }
        // The fold starts while the row is still leaving, so the two read as one motion.
        withAnimation(.spring(duration: 0.36, bounce: 0).delay(0.12), completionCriteria: .logicallyComplete) {
            collapse = 1
        } completion: {
            item.action()
            if coordinator.openID == id { coordinator.openID = nil }
            restoreIfStillHere()
        }
    }

    /// The row normally leaves with the action. If it stays (the change failed), bring it back.
    private func restoreIfStillHere() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            isCommitting = false
            isArmed = false
            finger = 0
            arm = ArmMotion()
            withAnimation(.spring(duration: 0.44, bounce: 0.06)) {
                collapse = 0
                offset = 0
            }
        }
    }
}

/// The first action stretching across the others, as a spring on its own clock. A SwiftUI animation
/// here gets cut short by the drag's constant updates, which made the merge snap in one frame.
struct ArmMotion: Hashable {
    private var from: CGFloat = 0
    private var to: CGFloat = 0
    private var start: Date = .distantPast

    private static let duration: Double = 0.42
    private static let bounce: Double = 0.22
    static let settleTime: Double = 0.9

    func value(at date: Date) -> CGFloat {
        let t = date.timeIntervalSince(start)
        guard t < Self.settleTime else { return to }
        let omega = 2 * Double.pi / Self.duration
        let zeta = 1 - Self.bounce
        let damped = omega * (1 - zeta * zeta).squareRoot()
        let remaining = exp(-zeta * omega * t) * (cos(damped * t) + zeta * omega / damped * sin(damped * t))
        return to + (from - to) * CGFloat(remaining)
    }

    func isMoving(at date: Date) -> Bool {
        date.timeIntervalSince(start) < Self.settleTime
    }

    /// Heads for a new target from wherever the spring is now.
    mutating func retarget(_ target: CGFloat, now: Date = .now) {
        guard target != to else { return }
        from = value(at: now)
        to = target
        start = now
    }
}

/// The pills behind the row. Only the offset animates through SwiftUI; the merge runs on its own clock.
private struct SwipeActionsLayer: View, Animatable {
    var offset: CGFloat
    var collapse: CGFloat
    let arm: ArmMotion
    /// Changes once the merge settles, so the timeline below re-evaluates and pauses.
    let armSettled: Int
    let armDistance: CGFloat
    let leading: [SwipeItem]
    let trailing: [SwipeItem]
    let onTap: (SwipeItem) -> Void

    static let pad: CGFloat = 6

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(offset, collapse) }
        set {
            offset = newValue.first
            collapse = newValue.second
        }
    }

    var body: some View {
        let isTrailing = offset < 0
        TimelineView(.animation(paused: !arm.isMoving(at: .now))) { context in
            SwipePills(
                reveal: abs(offset),
                isTrailing: isTrailing,
                collapse: min(max(collapse, 0), 1),
                arm: arm.value(at: context.date),
                armDistance: armDistance,
                items: isTrailing ? trailing : leading,
                onTap: onTap
            )
        }
        .opacity(abs(offset) > 0.5 ? 1 : 0)
    }
}

/// Lays out one side's pills for a given reveal. At the arm line the first action stretches across
/// the others, which stay in place, shrink and fade underneath it.
private struct SwipePills: View {
    let reveal: CGFloat
    let isTrailing: Bool
    /// Squeezes the pills toward the middle as a removed row folds away.
    let collapse: CGFloat
    /// 0 while the actions share the space, 1 once the first one covers it. Overshoots with the spring.
    let arm: CGFloat
    let armDistance: CGFloat
    /// The first item is the one a full swipe runs.
    let items: [SwipeItem]
    let onTap: (SwipeItem) -> Void

    private static let maxRadius: CGFloat = 20

    var body: some View {
        GeometryReader { proxy in
            let pad = SwipeActionsLayer.pad
            let stretch = min(max(arm, -0.2), 1.25)
            let progress = min(max(arm, 0), 1)
            // In the last stretch before the line the pills close the gap, so the merge has a lead-in.
            let lean = smoothstep(armDistance - 36, armDistance, reveal) * (1 - progress)
            let count = CGFloat(max(items.count, 1))
            let spacing = pad * (1 - progress) * (1 - 0.7 * lean)
            let available = max(0, reveal - 2 * pad - spacing * (count - 1))
            let even = available / count
            let fullHeight = max(0, (proxy.size.height - 2 * pad) * (1 - collapse))
            let midY = proxy.size.height / 2
            let stripMinX = isTrailing ? proxy.size.width - reveal : 0

            ZStack(alignment: .topLeading) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    // On screen the first action sits at the outer edge, like the system's.
                    let slot = CGFloat(isTrailing ? items.count - 1 - index : index)
                    let slotX = stripMinX + pad + slot * (even + spacing)
                    if index == 0 {
                        let width = max(0, lerp(even, available, stretch) + lean * 8)
                        let height = min(fullHeight, width)
                        let x = isTrailing ? slotX + even - width : slotX
                        // The icon glides from the middle to the side next to the row.
                        let nearRow = isTrailing ? min(width / 2, fullHeight / 2) : max(width / 2, width - fullHeight / 2)
                        let iconX = lerp(width / 2, nearRow, min(max(stretch, 0), 1.15))
                        let pop = 1 + 0.14 * sin(.pi * progress)
                        pill(item, width: width, height: height, fullHeight: fullHeight, iconX: iconX, pop: pop, iconOpacity: 1)
                            .opacity(min(max(width / 18, 0), 1))
                            .offset(x: x, y: midY - height / 2)
                            .zIndex(1)
                            .allowsHitTesting(width > 24)
                    } else {
                        let height = min(fullHeight, even)
                        let pull = (isTrailing ? 1 : -1) * even * 0.35 * progress
                        pill(item, width: even, height: height, fullHeight: fullHeight, iconX: even / 2, pop: 1,
                             iconOpacity: 1 - smoothstep(0, 0.45, progress))
                            .scaleEffect(lerp(1, 0.55, progress))
                            .opacity(min(max(even / 18, 0), 1) * (1 - smoothstep(0.35, 0.9, progress)))
                            .offset(x: slotX + pull, y: midY - height / 2)
                            .allowsHitTesting(even > 24 && progress < 0.3)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
    }

    private func pill(
        _ item: SwipeItem,
        width: CGFloat,
        height: CGFloat,
        fullHeight: CGFloat,
        iconX: CGFloat,
        pop: CGFloat,
        iconOpacity: CGFloat
    ) -> some View {
        // Starts as a dot, grows into a circle, then a rounded bar with the cards' softer corners.
        let shape = RoundedRectangle(cornerRadius: min(height / 2, Self.maxRadius), style: .continuous)
        let grow = min(max((width - 10) / max(fullHeight * 0.7, 1), 0.45), 1)
        return Button { onTap(item) } label: {
            shape
                .fill(item.tint.gradient)
                .frame(width: max(width, 0), height: max(height, 0))
                .overlay(alignment: .leading) {
                    Image(systemName: item.symbol)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Palette.onFill)
                        .frame(width: 32, height: 32)
                        .scaleEffect(grow * pop * (1 - collapse))
                        .opacity(min(max((width - 22) / 16, 0), 1) * iconOpacity)
                        .offset(x: iconX - 16)
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    private func smoothstep(_ edge0: CGFloat, _ edge1: CGFloat, _ x: CGFloat) -> CGFloat {
        let t = min(max((x - edge0) / max(edge1 - edge0, 0.0001), 0), 1)
        return t * t * (3 - 2 * t)
    }
}

private extension View {
    /// The sideways drag that moves a row: a touch pan on iOS, a two-finger trackpad swipe on the Mac.
    @ViewBuilder
    func swipeGesture(
        isEnabled: Bool,
        onBegan: @escaping () -> Void,
        onChanged: @escaping (CGFloat) -> Void,
        onEnded: @escaping (CGFloat) -> Void
    ) -> some View {
        #if os(iOS)
        gesture(SwipePan(isEnabled: isEnabled, onBegan: onBegan, onChanged: onChanged, onEnded: onEnded))
        #else
        background(TrackpadSwipe(isEnabled: isEnabled, onBegan: onBegan, onChanged: onChanged, onEnded: onEnded))
        #endif
    }
}

#if os(iOS)
/// A horizontal pan that only starts when the finger moves sideways, so vertical scrolling stays free.
private struct SwipePan: UIGestureRecognizerRepresentable {
    var isEnabled: Bool
    var onBegan: () -> Void
    var onChanged: (CGFloat) -> Void
    var onEnded: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            onBegan()
            onChanged(recognizer.translation(in: recognizer.view).x)
        case .changed:
            onChanged(recognizer.translation(in: recognizer.view).x)
        case .ended:
            onEnded(recognizer.velocity(in: recognizer.view).x)
        case .cancelled, .failed:
            onEnded(0)
        default:
            break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var isEnabled = true

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard isEnabled, let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y) * 1.3
        }
    }
}
#endif

#if os(macOS)
/// Two-finger trackpad swipes over the row. AppKit has no sideways scroll gesture for SwiftUI, so this
/// watches the window's scroll events and claims the ones that start sideways over this row; vertical
/// scrolling, mouse wheels and momentum pass through to the list untouched.
private struct TrackpadSwipe: NSViewRepresentable {
    var isEnabled: Bool
    var onBegan: () -> Void
    var onChanged: (CGFloat) -> Void
    var onEnded: (CGFloat) -> Void

    func makeNSView(context: Context) -> TrackpadSwipeView {
        let view = TrackpadSwipeView()
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: TrackpadSwipeView, context: Context) {
        view.isEnabled = isEnabled
        view.onBegan = onBegan
        view.onChanged = onChanged
        view.onEnded = onEnded
    }

    static func dismantleNSView(_ view: TrackpadSwipeView, coordinator: ()) {
        view.stopMonitoring()
    }
}

final class TrackpadSwipeView: NSView {
    var isEnabled = true
    var onBegan: () -> Void = {}
    var onChanged: (CGFloat) -> Void = { _ in }
    var onEnded: (CGFloat) -> Void = { _ in }

    private enum Phase { case idle, deciding, tracking, ignoring }
    private var phase = Phase.idle
    private var translation = CGSize.zero
    private var samples: [(time: TimeInterval, x: CGFloat)] = []
    private var monitor: Any?

    /// Clicks and hovers go to the row above.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stopMonitoring() } else { startMonitoring() }
    }

    private func startMonitoring() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self else { return event }
            return self.handle(event) ? nil : event
        }
    }

    func stopMonitoring() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if phase == .tracking { onEnded(0) }
        phase = .idle
    }

    /// Returns true when the event belongs to a sideways swipe on this row, so the list doesn't scroll.
    private func handle(_ event: NSEvent) -> Bool {
        guard event.hasPreciseScrollingDeltas, event.momentumPhase.isEmpty else { return false }
        // Content follows the fingers with natural scrolling, and the row moves like content.
        let delta = CGSize(width: event.scrollingDeltaX, height: event.scrollingDeltaY)

        if event.phase.contains(.began) {
            phase = isEnabled && isUnderPointer(event) ? .deciding : .idle
            translation = .zero
            samples = []
        }

        switch phase {
        case .idle, .ignoring:
            if event.phase.contains(.ended) || event.phase.contains(.cancelled) { phase = .idle }
            return false
        case .deciding:
            translation.width += delta.width
            translation.height += delta.height
            if abs(translation.width) > 4, abs(translation.width) > abs(translation.height) * 1.3 {
                phase = .tracking
                onBegan()
                record(event)
                onChanged(translation.width)
                return true
            }
            if abs(translation.height) > 4 || event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                phase = .ignoring
            }
            return false
        case .tracking:
            if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                phase = .idle
                onEnded(event.phase.contains(.cancelled) ? 0 : velocity())
                return true
            }
            translation.width += delta.width
            record(event)
            onChanged(translation.width)
            return true
        }
    }

    private func isUnderPointer(_ event: NSEvent) -> Bool {
        guard event.window === window else { return false }
        return bounds.contains(convert(event.locationInWindow, from: nil))
    }

    private func record(_ event: NSEvent) {
        samples.append((event.timestamp, translation.width))
        samples.removeAll { event.timestamp - $0.time > 0.08 }
    }

    /// Points per second over the last few events, like a touch pan's velocity.
    private func velocity() -> CGFloat {
        guard let first = samples.first, let last = samples.last, last.time > first.time else { return 0 }
        return (last.x - first.x) / CGFloat(last.time - first.time)
    }
}
#endif
