// SPDX-FileCopyrightText: 2026 Wyvern Contributors
// SPDX-License-Identifier: MIT

import AppKit
import WyvernCore

@MainActor
final class HealthTraceView: NSView {
    var presentation: HealthPresentation = HealthState.unknown.presentation {
        didSet { needsDisplay = true }
    }
    var reducedMotion = false
    var phase: CGFloat = 0
    var strokeWidth: CGFloat = 1
    var showsGrid = false
    var colorOverride: NSColor? {
        didSet { needsDisplay = true }
    }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        if showsGrid {
            Theme.line.withAlphaComponent(0.35).setStroke()
            let grid = NSBezierPath()
            var x: CGFloat = 0
            while x <= bounds.width {
                grid.move(to: NSPoint(x: x + 0.5, y: 0))
                grid.line(to: NSPoint(x: x + 0.5, y: bounds.height))
                x += 8
            }
            var y: CGFloat = 0
            while y <= bounds.height {
                grid.move(to: NSPoint(x: 0, y: y + 0.5))
                grid.line(to: NSPoint(x: bounds.width, y: y + 0.5))
                y += 8
            }
            grid.lineWidth = 1
            grid.stroke()
        }
        let color = colorOverride ?? Theme.color(hex: NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? presentation.darkHex
            : presentation.lightHex)
        color.setStroke()
        let path = beatPath()
        path.lineWidth = strokeWidth
        path.lineJoinStyle = .round
        path.lineCapStyle = .round
        path.stroke()
    }

    private func beatPath() -> NSBezierPath {
        let path = NSBezierPath()
        let width = bounds.width
        let mid = bounds.midY
        let amp = bounds.height * 0.38
        path.move(to: NSPoint(x: 0, y: mid))
        if presentation.beatsPerMinute <= 0 {
            if presentation.beatShapeID == "flatline" {
                var x: CGFloat = 0
                var on = true
                let offset = reducedMotion ? 0 : phase.truncatingRemainder(dividingBy: 12)
                while x < width {
                    let next = min(x + 6, width)
                    if on {
                        path.line(to: NSPoint(x: next, y: mid))
                    } else {
                        path.move(to: NSPoint(x: next, y: mid))
                    }
                    on.toggle()
                    x = next
                }
                _ = offset
            } else {
                path.line(to: NSPoint(x: width, y: mid))
            }
            return path
        }
        let scale = CGFloat(presentation.beatWidthScale)
        let spacing = max(18, 90 / CGFloat(max(presentation.beatsPerMinute, 1)) * 18) * scale
        var x: CGFloat = reducedMotion ? 4 : (-phase).truncatingRemainder(dividingBy: spacing)
        while x < width + spacing {
            let jitter = presentation.intervalJitterFraction
            let heightJitter = presentation.beatHeightJitterFraction
            let localAmp = amp * CGFloat(1 + heightJitter * 0.2)
            switch presentation.beatShapeID {
            case "wide-stretched":
                path.line(to: NSPoint(x: x, y: mid))
                path.line(to: NSPoint(x: x + 3 * scale, y: mid - localAmp * 0.4))
                path.line(to: NSPoint(x: x + 8 * scale, y: mid + localAmp * 0.15))
                path.line(to: NSPoint(x: x + 14 * scale, y: mid))
            case "jagged-spike":
                path.line(to: NSPoint(x: x, y: mid))
                path.line(to: NSPoint(x: x + 2, y: mid - localAmp))
                path.line(to: NSPoint(x: x + 4, y: mid + localAmp * 0.6))
                path.line(to: NSPoint(x: x + 6, y: mid))
            default:
                path.line(to: NSPoint(x: x, y: mid))
                path.line(to: NSPoint(x: x + 2, y: mid))
                path.line(to: NSPoint(x: x + 3, y: mid - localAmp))
                path.line(to: NSPoint(x: x + 4, y: mid + localAmp * 0.35))
                path.line(to: NSPoint(x: x + 6, y: mid))
            }
            x += spacing * CGFloat(1 + jitter * 0.1)
        }
        return path
    }
}

@MainActor
final class HealthGlyphView: NSView {
    var presentation: HealthPresentation = HealthState.unknown.presentation {
        didSet { needsDisplay = true }
    }
    var colorOverride: NSColor? {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        let color = colorOverride ?? Theme.color(hex: NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? presentation.darkHex
            : presentation.lightHex)
        color.setStroke()
        color.setFill()
        let inset = bounds.insetBy(dx: 2, dy: 2)
        switch presentation.glyphName {
        case "circle":
            NSBezierPath(ovalIn: inset).fill()
        case "triangle":
            let path = NSBezierPath()
            path.move(to: NSPoint(x: inset.midX, y: inset.minY))
            path.line(to: NSPoint(x: inset.maxX, y: inset.maxY))
            path.line(to: NSPoint(x: inset.minX, y: inset.maxY))
            path.close()
            path.fill()
        case "cross":
            let path = NSBezierPath()
            path.lineWidth = 1.6
            path.move(to: NSPoint(x: inset.minX, y: inset.minY))
            path.line(to: NSPoint(x: inset.maxX, y: inset.maxY))
            path.move(to: NSPoint(x: inset.maxX, y: inset.minY))
            path.line(to: NSPoint(x: inset.minX, y: inset.maxY))
            path.stroke()
        case "dash":
            let path = NSBezierPath()
            path.lineWidth = 2
            path.move(to: NSPoint(x: inset.minX, y: inset.midY))
            path.line(to: NSPoint(x: inset.maxX, y: inset.midY))
            path.stroke()
        default:
            break
        }
    }
}

@MainActor
final class HealthPanelRoot: NSView {
    override func isAccessibilityElement() -> Bool { true }

    override func accessibilityRole() -> NSAccessibility.Role? { .group }

    override func accessibilityIdentifier() -> String { "wyvern.netHealth.panel" }

    override func accessibilityChildren() -> [Any]? { subviews }
}

/// Toolbar badge. A borderless `NSButton`: stock tracking sends `action` to `target` on
/// mouse-up inside, and accessibility press and keyboard activation do the same.
@MainActor
final class NetworkHealthBadge: NSButton {
    var snapshot: NetworkHealthSnapshot = NetworkHealthSnapshot(
        host: "",
        scheme: "",
        state: .unknown,
        stats: .empty,
        samples: [],
        presentation: HealthState.unknown.presentation,
        probeKind: nil,
        resolvedIP: nil,
        protocolName: nil,
        enabled: true,
        probing: false,
        hopCount: nil,
        announcePolitely: false,
        accessibilityLabel: HealthState.unknown.accessibilityLabel(host: "", medianRTT: nil)
    ) {
        didSet {
            apply()
            needsDisplay = true
        }
    }
    private let glyph = HealthGlyphView()
    private let trace = HealthTraceView()
    private let label = NSTextField(labelWithString: "IDLE")
    /// The sweep is stopped. Hidden and occluded windows still set this so nothing starts a timer later.
    private var sweepPaused = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        title = ""
        isBordered = false
        bezelStyle = .shadowlessSquare
        setButtonType(.momentaryPushIn)
        imagePosition = .noImage
        wantsLayer = true
        glyph.translatesAutoresizingMaskIntoConstraints = false
        trace.translatesAutoresizingMaskIntoConstraints = false
        trace.strokeWidth = 1
        label.font = Theme.tabularMono(size: 11, weight: .medium)
        label.textColor = Theme.mute
        label.alignment = .right
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glyph)
        addSubview(trace)
        addSubview(label)
        let glyphLeading = glyph.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7)
        let glyphWidth = glyph.widthAnchor.constraint(equalToConstant: 10)
        let traceLeading = trace.leadingAnchor.constraint(equalTo: glyph.trailingAnchor, constant: 4)
        let traceWidth = trace.widthAnchor.constraint(equalToConstant: 28)
        let labelLeading = label.leadingAnchor.constraint(equalTo: trace.trailingAnchor, constant: 4)
        let labelTrailing = label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7)
        // The toolbar pins this badge to width 0 while it is hidden. Required pins of
        // 7+10+4+28+4+7 cannot reach 0, so AppKit logs an unsatisfiable chain.
        // 999 still beats the label's compression resistance while the badge is at 112.
        let yields = NSLayoutConstraint.Priority(rawValue: 999)
        for constraint in [glyphLeading, glyphWidth, traceLeading, traceWidth, labelLeading, labelTrailing] {
            constraint.priority = yields
        }
        NSLayoutConstraint.activate([
            glyphLeading,
            glyph.centerYAnchor.constraint(equalTo: centerYAnchor),
            glyphWidth,
            glyph.heightAnchor.constraint(equalToConstant: 10),
            traceLeading,
            trace.centerYAnchor.constraint(equalTo: centerYAnchor),
            traceWidth,
            trace.heightAnchor.constraint(equalToConstant: 14),
            labelLeading,
            labelTrailing,
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        setAccessibilityRole(.button)
        setAccessibilityIdentifier("wyvern.netHealth.badge")
        setAccessibilityElement(true)
        focusRingType = .exterior
        apply()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static let preferredWidth: CGFloat = 112

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.preferredWidth, height: MonoMetrics.netHealthBadgeHeight)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            pauseSweep(true)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(
            roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
            xRadius: MonoMetrics.netHealthBadgeRadius,
            yRadius: MonoMetrics.netHealthBadgeRadius
        )
        Theme.field.setFill()
        path.fill()
        Theme.line.setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    var extraAccessibilityChild: NSView?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    /// The glyph, trace, and label are drawing only. Every point inside is the button, so the
    /// label text field cannot take the click. `point` is in the superview's coordinates.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return bounds.contains(local) ? self : nil
    }

    override func accessibilityChildren() -> [Any]? {
        var kids: [Any] = subviews
        if let extraAccessibilityChild {
            kids.append(extraAccessibilityChild)
        }
        return kids
    }

    func setReducedMotion(_ reduced: Bool) {
        trace.reducedMotion = reduced
        trace.needsDisplay = true
    }

    /// The trace does not sweep. There is no timer and no display link to pause.
    func pauseSweep(_ pause: Bool) {
        sweepPaused = pause
        if sweepPaused {
            trace.phase = 0
        }
        trace.needsDisplay = true
    }

    private func apply() {
        glyph.presentation = snapshot.presentation
        trace.presentation = snapshot.presentation
        trace.strokeWidth = 1
        label.stringValue = badgeReadout(snapshot)
        let hex = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? snapshot.presentation.darkHex
            : snapshot.presentation.lightHex
        snapColor(hex)
        setAccessibilityLabel(snapshot.accessibilityLabel)
        if snapshot.announcePolitely {
            NSAccessibility.post(element: self, notification: .announcementRequested, userInfo: [
                .announcement: snapshot.accessibilityLabel as NSString
            ])
        }
    }

    /// Milliseconds for a measured state. Idle and offline keep the state word so OFFLINE fits the fixed pill.
    private func badgeReadout(_ snapshot: NetworkHealthSnapshot) -> String {
        switch snapshot.state {
        case .good, .fair, .poor:
            if let ms = snapshot.stats.medianMilliseconds {
                return "\(ms) ms"
            }
            return snapshot.presentation.label
        case .unknown, .offline:
            return snapshot.presentation.label
        }
    }

    private func snapColor(_ hex: String) {
        applyColor(Theme.color(hex: hex))
    }

    private func applyColor(_ color: NSColor) {
        label.textColor = color
        glyph.colorOverride = color
        trace.colorOverride = color
    }
}

@MainActor
final class NetworkHealthPanelController: NSViewController {
    let service: NetworkHealthService
    private let trace = HealthTraceView()
    private let rttLabel = NSTextField(labelWithString: "—")
    private let hostValue = NSTextField(labelWithString: "—")
    private let ipValue = NSTextField(labelWithString: "—")
    private let protoValue = NSTextField(labelWithString: "—")
    private let jitterValue = NSTextField(labelWithString: "—")
    private let lossValue = NSTextField(labelWithString: "—")
    private let hopsValue = NSTextField(labelWithString: "—")
    private let probeValue = NSTextField(labelWithString: "—")
    private let hopsList = NSTextField(wrappingLabelWithString: "")
    private let traceButton = DepthButton(title: "Trace", kind: .secondary)
    private let contentStack = NSStackView()
    private let inset: CGFloat = 20
    private let rowSpacing: CGFloat = 12
    private var protocolRow: NSGridRow?
    private var layoutSignature = ""

    init(service: NetworkHealthService) {
        self.service = service
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let root = HealthPanelRoot(frame: NSRect(x: 0, y: 0, width: MonoMetrics.netHealthPanelWidth, height: 340))
        root.wantsLayer = true
        view = root

        trace.showsGrid = true
        trace.strokeWidth = 1.8
        trace.translatesAutoresizingMaskIntoConstraints = false
        rttLabel.font = Theme.tabularMono(size: 24, weight: .medium)
        rttLabel.textColor = Theme.text
        rttLabel.alignment = .center

        let captions = ["Host", "IP", "Protocol", "Jitter", "Loss", "Hops", "Probe"]
        let values = [hostValue, ipValue, protoValue, jitterValue, lossValue, hopsValue, probeValue]
        let rows: [[NSView]] = zip(captions, values).map { pair in
            let (caption, value) = pair
            return [makeCaption(caption), configuredValue(value)] as [NSView]
        }
        let grid = NSGridView(views: rows)
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.rowSpacing = rowSpacing
        grid.columnSpacing = 14
        grid.column(at: 0).width = 76
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .fill
        protocolRow = grid.row(at: 2)

        probeValue.setAccessibilityIdentifier("wyvern.netHealth.probeKind")
        probeValue.setAccessibilityElement(true)
        probeValue.setAccessibilityRole(.staticText)

        hopsList.font = Theme.mono(size: 11)
        hopsList.textColor = Theme.text
        hopsList.alignment = .left
        hopsList.preferredMaxLayoutWidth = MonoMetrics.netHealthPanelWidth - inset * 2
        hopsList.isHidden = hopsList.stringValue.isEmpty

        traceButton.target = self
        traceButton.action = #selector(runTrace)
        traceButton.setAccessibilityIdentifier("wyvern.netHealth.trace")
        traceButton.applySettingsStyle()

        contentStack.orientation = .vertical
        contentStack.alignment = .centerX
        contentStack.spacing = rowSpacing
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.addArrangedSubview(trace)
        contentStack.addArrangedSubview(rttLabel)
        contentStack.addArrangedSubview(grid)
        contentStack.addArrangedSubview(hopsList)
        contentStack.addArrangedSubview(traceButton)
        root.addSubview(contentStack)
        NSLayoutConstraint.activate([
            contentStack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: inset),
            contentStack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -inset),
            contentStack.topAnchor.constraint(equalTo: root.topAnchor, constant: inset),
            trace.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
            trace.heightAnchor.constraint(equalToConstant: 64),
            grid.widthAnchor.constraint(equalTo: contentStack.widthAnchor)
        ])
        // Stopped sweep. Redraw only when apply() receives a new snapshot.
        apply(service.currentSnapshot)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        resizeToFit()
    }

    func apply(_ snapshot: NetworkHealthSnapshot) {
        trace.presentation = snapshot.presentation
        if let ms = snapshot.stats.medianMilliseconds {
            rttLabel.stringValue = "\(ms) ms"
        } else {
            rttLabel.stringValue = "—"
        }
        hostValue.stringValue = snapshot.host.isEmpty ? "—" : snapshot.host
        ipValue.stringValue = snapshot.resolvedIP ?? "—"
        if let proto = snapshot.protocolName, !proto.isEmpty {
            protoValue.stringValue = proto
            protocolRow?.isHidden = false
        } else {
            protoValue.stringValue = ""
            protocolRow?.isHidden = true
        }
        if let jitter = snapshot.stats.jitterMilliseconds {
            jitterValue.stringValue = "\(jitter) ms"
        } else {
            jitterValue.stringValue = "—"
        }
        lossValue.stringValue = String(format: "%.1f%%", snapshot.stats.lossPercent)
        if let hops = snapshot.hopCount {
            hopsValue.stringValue = "\(hops)"
        } else {
            hopsValue.stringValue = "—"
        }
        let kind = snapshot.probeKind?.displayName ?? "—"
        probeValue.stringValue = kind
        probeValue.setAccessibilityLabel(kind)
        probeValue.setAccessibilityValue(kind)
        view.setAccessibilityLabel("Network health \(kind)")
        trace.reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        trace.needsDisplay = true
        updateLayoutIfNeeded()
    }

    @objc private func runTrace() {
        hopsList.stringValue = "Tracing…"
        hopsList.isHidden = false
        updateLayoutIfNeeded()
        service.trace { [weak self] result in
            Task { @MainActor in
                self?.showTrace(result)
            }
        }
    }

    private func showTrace(_ result: TracerouteResult) {
        switch result {
        case .hops(let hops):
            hopsList.stringValue = hops.map { hop in
                let rtt = hop.rtt.map { String(format: "%.0f ms", $0 * 1000) } ?? "*"
                return "\(hop.ttl)  \(hop.ip ?? "*")  \(rtt)"
            }.joined(separator: "\n")
        case .unavailable:
            hopsList.stringValue = "Trace unavailable"
        case .cancelled:
            hopsList.stringValue = "Trace cancelled"
        }
        hopsList.isHidden = hopsList.stringValue.isEmpty
        updateLayoutIfNeeded()
    }

    private func makeCaption(_ title: String) -> NSTextField {
        let field = NSTextField(labelWithString: title)
        field.font = Theme.font(size: 12, weight: .semibold)
        field.textColor = Theme.mute
        field.alignment = .right
        field.setContentHuggingPriority(.required, for: .horizontal)
        field.setContentCompressionResistancePriority(.required, for: .horizontal)
        return field
    }

    private func configuredValue(_ field: NSTextField) -> NSTextField {
        field.font = Theme.font(size: 12)
        field.textColor = Theme.text
        field.alignment = .left
        field.lineBreakMode = .byTruncatingTail
        field.maximumNumberOfLines = 1
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    private func updateLayoutIfNeeded() {
        let signature = [
            hostValue.stringValue,
            ipValue.stringValue,
            protoValue.stringValue,
            protocolRow?.isHidden == true ? "0" : "1",
            jitterValue.stringValue,
            lossValue.stringValue,
            hopsValue.stringValue,
            probeValue.stringValue,
            hopsList.stringValue,
            hopsList.isHidden ? "h0" : "h1",
            rttLabel.stringValue
        ].joined(separator: "\u{1f}")
        guard signature != layoutSignature else { return }
        layoutSignature = signature
        resizeToFit()
    }

    private func resizeToFit() {
        guard isViewLoaded else { return }
        view.layoutSubtreeIfNeeded()
        let height = ceil(contentStack.fittingSize.height + inset * 2)
        guard height > 40 else { return }
        if abs(view.frame.height - height) < 0.5, abs(preferredContentSize.height - height) < 0.5 {
            return
        }
        let size = NSSize(width: MonoMetrics.netHealthPanelWidth, height: height)
        view.setFrameSize(size)
        preferredContentSize = size
    }
}
