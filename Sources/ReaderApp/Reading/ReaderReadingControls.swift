import SwiftUI
import UIKit
#if DEBUG
import OSLog
#endif

/// Sends the real pointer lifecycle to the existing motion owner. A delayed
/// DragGesture threshold cannot represent DOWN, a stationary hold, or CANCEL.
struct ReaderControlTouchCap: UIViewRepresentable {
    let label: String
    let began: (TimeInterval) -> Void
    let changed: (CGFloat, TimeInterval) -> Void
    let ended: (CGFloat, TimeInterval) -> Void
    let cancelled: () -> Void
    let activated: () -> Void

    func makeUIView(context: Context) -> ReaderControlTouchCapView {
        let view = ReaderControlTouchCapView()
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: ReaderControlTouchCapView, context: Context) {
        view.accessibilityLabel = label
        view.began = began; view.changed = changed; view.ended = ended
        view.cancelled = cancelled; view.activated = activated
    }

    static func dismantleUIView(_ view: ReaderControlTouchCapView, coordinator: ()) { view.retire() }
}

final class ReaderControlTouchCapView: UIView {
    var began: ((TimeInterval) -> Void)?
    var changed: ((CGFloat, TimeInterval) -> Void)?
    var ended: ((CGFloat, TimeInterval) -> Void)?
    var cancelled: (() -> Void)?
    var activated: (() -> Void)?
    private weak var pointer: UITouch?
    private var originY: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = "control-grabber"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let activeTouches = event?.allTouches?.filter { $0.phase != .ended && $0.phase != .cancelled }.count ?? touches.count
        guard pointer == nil, touches.count == 1, activeTouches == 1, let touch = touches.first else { return }
        pointer = touch
        originY = touch.location(in: nil).y
        began?(touch.timestamp)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let pointer, touches.contains(pointer) else { return }
        changed?(pointer.location(in: nil).y - originY, pointer.timestamp)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = pointer, touches.contains(touch) else { return }
        pointer = nil
        ended?(touch.location(in: nil).y - originY, touch.timestamp)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let pointer, touches.contains(pointer) else { return }
        cancelPointer()
    }

    func cancelPointer() {
        guard pointer != nil else { return }
        pointer = nil
        cancelled?()
    }

    func retire() {
        // The reader owner revokes its clock on disappearance. Retiring a UIKit
        // bridge must not publish back into SwiftUI's removal transaction.
        pointer = nil
        began = nil; changed = nil; ended = nil; cancelled = nil; activated = nil
        isUserInteractionEnabled = false
        isAccessibilityElement = false
    }

    override func accessibilityActivate() -> Bool { activated?(); return activated != nil }
}

/// Native pointer/keyboard ownership, retaining Host@33f7c7b
/// ReaderControlPanel.ets:1739–1770 and ReaderControlGeometry.ts:46–48.
struct ReaderChapterProgressSlider: UIViewRepresentable {
    let value: Double
    let changed: (Double) -> Void
    let committed: (Double) -> Void
    let cancelled: () -> Void
    @Environment(\.colorScheme) private var scheme

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> ReaderChapterProgressSliderView {
        let view = ReaderChapterProgressSliderView(frame: .zero)
        view.minimumValue = 0
        view.maximumValue = 100
        view.isContinuous = true
        view.accessibilityLabel = "章节阅读进度"
        view.accessibilityIdentifier = "chapter-progress"
        view.addTarget(context.coordinator, action: #selector(Coordinator.preview(_:)), for: .valueChanged)
        view.addTarget(context.coordinator, action: #selector(Coordinator.commit(_:)), for: [.touchUpInside, .touchUpOutside])
        view.addTarget(context.coordinator, action: #selector(Coordinator.cancel(_:)), for: .touchCancel)
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: ReaderChapterProgressSliderView, context: Context) {
        context.coordinator.parent = self
        view.applyPalette(ReaderPalette(scheme))
        if !view.isTracking && !view.isScrubbingTrack {
            view.setValue(Float(min(1, max(0, value)) * 100), animated: false)
        }
    }

    static func dismantleUIView(_ view: ReaderChapterProgressSliderView, coordinator: Coordinator) {
        view.retireTrackGesture()
        view.removeTarget(coordinator, action: nil, for: .allEvents)
    }

    final class Coordinator: NSObject {
        var parent: ReaderChapterProgressSlider
        private var completedTrackSequence: UUID?
        init(_ parent: ReaderChapterProgressSlider) { self.parent = parent }

        private func fraction(_ view: ReaderChapterProgressSliderView) -> Double {
            let percent = (Double(view.value) * 10).rounded() / 10
            view.setValue(Float(percent), animated: false)
            return percent / 100
        }

        @objc func preview(_ view: ReaderChapterProgressSliderView) {
            if let sequence = view.ownedTrackSequenceID,
               completedTrackSequence == sequence || !view.acceptsTrackPreview { return }
            parent.changed(fraction(view))
        }

        private func claimTerminal(_ view: ReaderChapterProgressSliderView, cancelled: Bool) -> Bool {
            if let sequence = view.ownedTrackSequenceID {
                guard completedTrackSequence != sequence, view.acceptsTrackTerminal(cancelled: cancelled) else {
                    view.traceProgress(cancelled ? "target.cancel.rejected" : "target.commit.rejected")
                    return false
                }
                completedTrackSequence = sequence
            }
            view.traceProgress(cancelled ? "target.cancel.accepted" : "target.commit.accepted")
            return true
        }

        @objc func commit(_ view: ReaderChapterProgressSliderView) {
            guard claimTerminal(view, cancelled: false) else { return }
            parent.committed(fraction(view))
        }

        @objc func cancel(_ view: ReaderChapterProgressSliderView) {
            guard claimTerminal(view, cancelled: true) else { return }
            parent.cancelled()
        }
    }
}

final class ReaderChapterProgressSliderView: UISlider, UIGestureRecognizerDelegate {
    private var paletteScheme: ColorScheme?
    private var ownsTrackTouch = false
    private enum TrackPhase { case tracking, ending, cancelling }
    private var trackPhase: TrackPhase?
    private(set) var ownedTrackSequenceID: UUID?
    private weak var candidateTrackTouch: UITouch?
    private lazy var trackPress: UILongPressGestureRecognizer = {
        let gesture = UILongPressGestureRecognizer(target: self, action: #selector(trackPressed(_:)))
        gesture.minimumPressDuration = 0
        gesture.allowableMovement = .greatestFiniteMagnitude
        gesture.cancelsTouchesInView = true
        gesture.delaysTouchesBegan = false
        gesture.delaysTouchesEnded = false
        gesture.delegate = self
        return gesture
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        addGestureRecognizer(trackPress)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        addGestureRecognizer(trackPress)
    }

    var isScrubbingTrack: Bool { ownsTrackTouch }
    var acceptsTrackPreview: Bool { trackPhase == .tracking }

    func acceptsTrackTerminal(cancelled: Bool) -> Bool {
        switch trackPhase {
        case .ending: return !cancelled
        case .cancelling: return cancelled
        default: return false
        }
    }

    func traceProgress(_ event: String) {
        #if DEBUG
        Logger(subsystem: "io.reader.minliny", category: "reader-gestures")
            .debug("slider event=\(event, privacy: .public) sequence=\(self.ownedTrackSequenceID?.uuidString ?? "native", privacy: .public) value=\(self.value) tracking=\(self.isTracking) ownsTrack=\(self.ownsTrackTouch)")
        #endif
    }

    override func trackRect(forBounds bounds: CGRect) -> CGRect {
        let native = super.trackRect(forBounds: bounds)
        return CGRect(x: native.minX, y: native.midY - 2.5, width: native.width, height: 5)
    }

    func applyPalette(_ palette: ReaderPalette) {
        guard paletteScheme != palette.scheme else { return }
        paletteScheme = palette.scheme
        minimumTrackTintColor = UIColor(palette.accent)
        maximumTrackTintColor = UIColor(palette.border)
        let thumb = UIGraphicsImageRenderer(size: CGSize(width: 18, height: 18)).image { renderer in
            let lineWidth: CGFloat = 2.778
            let rect = CGRect(x: 0, y: 0, width: 18, height: 18).insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
            renderer.cgContext.setFillColor(UIColor(palette.app("TOK_SURFACE_SOLID_OPAQUE")).cgColor)
            renderer.cgContext.setStrokeColor(UIColor(palette.accent).cgColor)
            renderer.cgContext.setLineWidth(lineWidth)
            renderer.cgContext.addEllipse(in: rect)
            renderer.cgContext.drawPath(using: .fillStroke)
        }
        setThumbImage(thumb, for: .normal)
        setThumbImage(thumb, for: .highlighted)
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        // UIKit did not deliver endTracking for the prior off-thumb override.
        // The public continuous recognizer owns those touches through release
        // or cancellation; native thumb touches retain UISlider's lifecycle.
        guard candidateTrackTouch !== touch, !ownsTrackTouch,
              isOnCurrentThumb(touch.location(in: self)) else { return false }
        ownedTrackSequenceID = nil; trackPhase = nil
        return super.beginTracking(touch, with: event)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer === trackPress else { return true }
        let location = touch.location(in: self)
        guard isEnabled, bounds.contains(location), !isOnCurrentThumb(location) else {
            candidateTrackTouch = nil
            return false
        }
        candidateTrackTouch = touch
        return true
    }

    private func isOnCurrentThumb(_ location: CGPoint) -> Bool {
        thumbRect(forBounds: bounds, trackRect: trackRect(forBounds: bounds), value: value)
            .insetBy(dx: -4, dy: -4).contains(location)
    }

    @objc private func trackPressed(_ gesture: UILongPressGestureRecognizer) {
        let location = gesture.location(in: self)
        switch gesture.state {
        case .began:
            guard isEnabled, bounds.contains(location) else { return }
            ownsTrackTouch = true
            ownedTrackSequenceID = UUID(); trackPhase = .tracking
            isHighlighted = true
            traceProgress("track.begin")
            if !updateTrackValue(at: location) { finishTrack(cancelled: true) }
        case .changed:
            guard ownsTrackTouch else { return }
            updateTrackValue(at: location)
        case .ended:
            guard ownsTrackTouch else { candidateTrackTouch = nil; return }
            updateTrackValue(at: location)
            finishTrack(cancelled: false, endedInside: bounds.contains(location))
        case .cancelled, .failed:
            finishTrack(cancelled: true)
        default: break
        }
    }

    private func finishTrack(cancelled: Bool, endedInside: Bool = true) {
        candidateTrackTouch = nil
        guard ownsTrackTouch else { return }
        trackPhase = cancelled ? .cancelling : .ending
        ownsTrackTouch = false
        isHighlighted = false
        traceProgress(cancelled ? "track.cancel" : "track.end")
        sendActions(for: cancelled ? .touchCancel : (endedInside ? .touchUpInside : .touchUpOutside))
    }

    func retireTrackGesture() {
        finishTrack(cancelled: true)
        trackPress.isEnabled = false
    }

    @discardableResult
    private func updateTrackValue(at location: CGPoint) -> Bool {
        let track = trackRect(forBounds: bounds)
        let first = thumbRect(forBounds: bounds, trackRect: track, value: minimumValue).midX
        let last = thumbRect(forBounds: bounds, trackRect: track, value: maximumValue).midX
        let span = last - first
        guard location.x.isFinite, span.isFinite, abs(span) > .ulpOfOne else { return false }
        // Preserve the sign for native right-to-left slider geometry.
        let fraction = min(1, max(0, (location.x - first) / span))
        setValue(minimumValue + Float(fraction) * (maximumValue - minimumValue), animated: false)
        sendActions(for: .valueChanged)
        return true
    }

    override func accessibilityIncrement() { adjustAccessibly(by: 0.1) }
    override func accessibilityDecrement() { adjustAccessibly(by: -0.1) }

    private func adjustAccessibly(by step: Float) {
        if ownsTrackTouch {
            finishTrack(cancelled: true)
            trackPress.isEnabled = false; trackPress.isEnabled = true
        }
        ownedTrackSequenceID = nil; trackPhase = nil
        setValue(min(maximumValue, max(minimumValue, value + step)), animated: false)
        sendActions(for: .valueChanged)
        sendActions(for: .touchUpInside)
    }
}

struct ReaderTrackSlider: View {
    let value: Double
    let changed: (Double) -> Void
    let committed: (Double) -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var dragging = false
    private var clamped: Double { min(1, max(0, value)) }
    var body: some View {
        GeometryReader { geometry in
            let length = max(1, geometry.size.width - 20)
            ZStack(alignment: .leading) {
                Capsule().fill(ReaderPalette(scheme).primarySoft).frame(height: 8)
                Capsule().fill(ReaderPalette(scheme).green).frame(width: 10 + length * clamped, height: 8)
                Circle().fill(ReaderPalette(scheme).green).frame(width: 20, height: 20).offset(x: length * clamped)
            }.frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                    dragging = true
                    changed(min(1, max(0, (event.location.x - 10) / length)))
                }.onEnded { event in
                    dragging = false
                    committed(min(1, max(0, (event.location.x - 10) / length)))
                })
        }.frame(height: 44).accessibilityElement().accessibilityValue("\(Int(clamped * 100))%")
            .accessibilityAdjustableAction { direction in
                let next = min(1, max(0, clamped + (direction == .increment ? 0.05 : -0.05)))
                changed(next); committed(next)
            }
    }
}
