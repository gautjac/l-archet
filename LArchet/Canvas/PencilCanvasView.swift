import UIKit

/// The expressive canvas. A custom `UIView` that:
///  - tracks `UITouch` with full Pencil data — `force`, `altitudeAngle`, `azimuthAngle`,
///    and `rollAngle` (Apple Pencil Pro barrel roll) — pushing each sample into the
///    `Performance` so the synth follows the pencil;
///  - renders glowing strokes whose width follows force and whose bloom pulses with the
///    live audio level;
///  - hosts a `UIPencilInteraction` for the **squeeze** gesture and tap;
///  - previews the note under a **hovering** Pencil (no contact) via hover-phase touches.
///
/// Finger input works too (no force/tilt/roll — it degrades to fixed-amplitude playing).
final class PencilCanvasView: UIView, UIPencilInteractionDelegate {

    var performance: Performance!
    /// Called on the main thread when the squeeze gesture fires, so SwiftUI can flash UI.
    var onSqueeze: (() -> Void)?

    private var strokes: [Stroke] = []
    private var activeStroke: Stroke?
    private var activeTouch: UITouch?
    private var displayLink: CADisplayLink?

    // Hover state (Pencil hovering above the glass).
    private var hoverPoint: CGPoint?

    // MARK: - Init

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        backgroundColor = .clear
        isMultipleTouchEnabled = false
        isUserInteractionEnabled = true

        // Pencil Pro / Pencil 2 interactions: squeeze, double-tap, etc.
        let interaction = UIPencilInteraction()
        interaction.delegate = self
        addInteraction(interaction)

        // Hover: a UIHoverGestureRecognizer reports Pencil hover above the glass.
        let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleHover(_:)))
        addGestureRecognizer(hover)

        // A display link drives the glow animation and a steady visual pulse.
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    deinit { displayLink?.invalidate() }

    // MARK: - Touch handling

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard activeTouch == nil, let touch = touches.first else { return }
        activeTouch = touch
        let stroke = Stroke(colorIndex: performance.currentVoix.colorIndex,
                            birth: CACurrentMediaTime())
        activeStroke = stroke
        strokes.append(stroke)
        trim()

        performance.begin(sample(from: touch))
        addPoint(from: touch, to: stroke)
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch),
              let stroke = activeStroke else { return }
        // Use coalesced touches for high-frequency Pencil sampling (smooth pitch sweeps).
        let samples = event?.coalescedTouches(for: touch) ?? [touch]
        for t in samples {
            performance.play(sample(from: t))
            addPoint(from: t, to: stroke)
        }
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        endStroke(touches)
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endStroke(touches)
    }

    private func endStroke(_ touches: Set<UITouch>) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        performance.end()
        activeTouch = nil
        activeStroke = nil
    }

    private func addPoint(from touch: UITouch, to stroke: Stroke) {
        let loc = touch.preciseLocation(in: self)
        let isPencil = touch.type == .pencil
        let force: CGFloat
        if isPencil && touch.maximumPossibleForce > 0 {
            force = touch.force / touch.maximumPossibleForce
        } else {
            force = 0.65
        }
        let width = 2.5 + force * 16
        stroke.points.append(StrokePoint(location: loc, force: force, width: width))
    }

    /// Build a normalized `Performance.Sample` from a `UITouch`.
    private func sample(from touch: UITouch) -> Performance.Sample {
        let loc = touch.preciseLocation(in: self)
        let w = max(bounds.width, 1)
        let h = max(bounds.height, 1)
        let isPencil = touch.type == .pencil

        let pressure: Double
        if isPencil && touch.maximumPossibleForce > 0 {
            pressure = Double(touch.force / touch.maximumPossibleForce)
        } else {
            pressure = 0
        }

        // altitudeAngle: 0 = flat against glass, π/2 = perpendicular. Pencil only.
        let altitude = isPencil ? Double(touch.altitudeAngle) : Double.pi / 2

        // rollAngle: Apple Pencil Pro barrel-roll, radians. Guarded for OS availability and
        // gracefully 0 on non-Pro pencils / finger.
        var roll = 0.0
        if isPencil {
            roll = Double(currentRollAngle(for: touch))
        }

        return Performance.Sample(
            x: Double(loc.x / w),
            y: Double(loc.y / h),
            pressure: pressure,
            altitude: altitude,
            roll: roll,
            isPencil: isPencil)
    }

    /// Reads Apple Pencil Pro barrel-roll. `rollAngle` is available on iPadOS 17.5+; we
    /// guard it so older SDKs/runtimes degrade to no roll.
    private func currentRollAngle(for touch: UITouch) -> CGFloat {
        if #available(iOS 17.5, *) {
            return touch.rollAngle
        }
        return 0
    }

    // MARK: - Hover (Pencil above the glass)

    @objc private func handleHover(_ g: UIHoverGestureRecognizer) {
        let w = max(bounds.width, 1)
        switch g.state {
        case .began, .changed:
            let p = g.location(in: self)
            hoverPoint = p
            performance.hover(x: Double(p.x / w), active: true)
        default:
            hoverPoint = nil
            performance.hover(x: 0, active: false)
        }
        setNeedsDisplay()
    }

    // MARK: - UIPencilInteractionDelegate

    /// iPadOS 17.5+ rich API: distinguishes squeeze from tap and carries gesture phase.
    @available(iOS 17.5, *)
    func pencilInteraction(_ interaction: UIPencilInteraction,
                           didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
        // Fire once, on the "ended" phase, so a single squeeze = one toggle.
        if squeeze.phase == .ended {
            fireSqueeze()
        }
    }

    /// Legacy fallback: the classic single tap action (double-tap on Pencil 2). Lets the
    /// app respond to the barrel control even on hardware/OS without the squeeze API.
    func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
        fireSqueeze()
    }

    private func fireSqueeze() {
        performance.squeeze()
        onSqueeze?()
    }

    // MARK: - Maintenance

    /// Cap stroke history so the canvas stays light during long sessions.
    private func trim() {
        let maxStrokes = 120
        if strokes.count > maxStrokes {
            strokes.removeFirst(strokes.count - maxStrokes)
        }
    }

    func clear() {
        strokes.removeAll()
        activeStroke = nil
        setNeedsDisplay()
    }

    // MARK: - Animation

    @objc private func tick() {
        // Continuous repaint while sounding or fading, for the live glow pulse.
        if performance.isPlaying || !strokes.isEmpty || hoverPoint != nil {
            setNeedsDisplay()
        }
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let now = CACurrentMediaTime()
        let level = CGFloat(performance.synth.level)

        // Faint scale gridlines — the "frets" of the canvas, so the player feels the map.
        drawFretlines(in: ctx)

        for stroke in strokes {
            drawStroke(stroke, in: ctx, now: now, level: level)
        }

        // Hover indicator: a soft vertical guide + halo at the previewed pitch column.
        if let hp = hoverPoint {
            drawHover(at: hp, in: ctx)
        }
    }

    private func drawFretlines(in ctx: CGContext) {
        let scale = performance.currentScale
        let total = scale.intervals.count * performance.octaveSpan
        guard total > 0 else { return }
        ctx.saveGState()
        let lineColor = Theme.uiLine.withAlphaComponent(0.10)
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(1)
        for i in 0...total {
            let x = bounds.width * CGFloat(i) / CGFloat(total)
            ctx.move(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x, y: bounds.height))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawStroke(_ stroke: Stroke, in ctx: CGContext, now: CFTimeInterval, level: CGFloat) {
        guard stroke.points.count > 1 else {
            // A lone dot (a tap) still gets a glow bead.
            if let p = stroke.points.first {
                let c = Theme.uiVoix(stroke.colorIndex)
                drawGlowDot(p.location, radius: p.width, color: c, in: ctx, level: level)
            }
            return
        }
        let isActive = stroke === activeStroke
        let age = now - stroke.birth
        // Strokes fade slowly over ~14s so the canvas breathes but recent play stays vivid.
        let fade = max(0, 1 - age / 14.0)
        let baseAlpha = isActive ? 1.0 : (0.18 + 0.55 * fade)
        let color = Theme.uiVoix(stroke.colorIndex)
        let glowBoost = isActive ? (0.5 + level) : 0.5

        // Outer bloom.
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setShadow(offset: .zero, blur: 16 * glowBoost,
                      color: color.withAlphaComponent(0.7 * baseAlpha).cgColor)
        strokePath(stroke, in: ctx, widthScale: 1.0,
                   color: color.withAlphaComponent(0.85 * baseAlpha))
        ctx.restoreGState()

        // Bright core.
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        strokePath(stroke, in: ctx, widthScale: 0.45,
                   color: Theme.uiResonanceHi.withAlphaComponent(0.9 * baseAlpha))
        ctx.restoreGState()
    }

    private func strokePath(_ stroke: Stroke, in ctx: CGContext,
                            widthScale: CGFloat, color: UIColor) {
        // Draw as a sequence of variable-width segments (force-modulated thickness).
        ctx.setStrokeColor(color.cgColor)
        let pts = stroke.points
        for i in 1..<pts.count {
            let a = pts[i - 1], b = pts[i]
            ctx.setLineWidth(max(0.8, b.width * widthScale))
            ctx.move(to: a.location)
            ctx.addLine(to: b.location)
            ctx.strokePath()
        }
    }

    private func drawGlowDot(_ p: CGPoint, radius: CGFloat, color: UIColor,
                             in ctx: CGContext, level: CGFloat) {
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 14 * (0.6 + level),
                      color: color.withAlphaComponent(0.8).cgColor)
        ctx.setFillColor(color.cgColor)
        let r = max(2, radius * 0.6)
        ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        ctx.restoreGState()
    }

    private func drawHover(at p: CGPoint, in ctx: CGContext) {
        ctx.saveGState()
        let c = Theme.uiResonance.withAlphaComponent(0.35)
        ctx.setStrokeColor(c.cgColor)
        ctx.setLineWidth(1.5)
        ctx.setLineDash(phase: 0, lengths: [4, 6])
        ctx.move(to: CGPoint(x: p.x, y: 0))
        ctx.addLine(to: CGPoint(x: p.x, y: bounds.height))
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
        // Halo at the hover height.
        ctx.setShadow(offset: .zero, blur: 18,
                      color: Theme.uiResonance.withAlphaComponent(0.6).cgColor)
        ctx.setFillColor(Theme.uiResonanceHi.withAlphaComponent(0.5).cgColor)
        let r: CGFloat = 9
        ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        ctx.restoreGState()
    }
}
