// SPDX-FileCopyrightText: 2026 Wyvern Contributors
// SPDX-License-Identifier: MIT

import AppKit
import WyvernCore

/// Address-bar and new-tab suggestion list. Rows come from `HistoryMatcher`.
@MainActor
final class SuggestionController {
    var onPick: ((HistorySuggestion) -> Void)?

    private let list = SuggestionListView()
    private weak var anchor: NSView?
    private var monitor: Any?

    var isVisible: Bool {
        list.superview != nil && !list.isHidden
    }

    func update(_ items: [HistorySuggestion], query: String, anchor: NSView) {
        self.anchor = anchor
        guard !items.isEmpty, let host = anchor.window?.contentView else {
            dismiss()
            return
        }
        list.apply(items, query: query)
        if list.superview !== host {
            host.addSubview(list, positioned: .above, relativeTo: nil)
        }
        position(anchor: anchor, host: host)
        list.isHidden = false
        installMonitor()
    }

    func reposition() {
        guard isVisible, let anchor, let host = anchor.window?.contentView else { return }
        if list.superview !== host {
            host.addSubview(list, positioned: .above, relativeTo: nil)
        }
        position(anchor: anchor, host: host)
    }

    func dismiss() {
        list.isHidden = true
        list.removeFromSuperview()
        anchor = nil
        guard let token = monitor else { return }
        monitor = nil
        // Removing a monitor from inside its own callback can drop the event. Drop it next turn.
        DispatchQueue.main.async {
            NSEvent.removeMonitor(token)
        }
    }

    /// Up/Down, Return on a highlighted row, and Escape. Return with nothing highlighted
    /// falls through so the field can still submit the typed text.
    func handle(_ commandSelector: Selector) -> Bool {
        guard isVisible else { return false }
        if commandSelector == #selector(NSResponder.moveDown(_:)) {
            list.moveSelection(by: 1)
            return true
        }
        if commandSelector == #selector(NSResponder.moveUp(_:)) {
            list.moveSelection(by: -1)
            return true
        }
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            guard let item = list.selectedItem else { return false }
            onPick?(item)
            dismiss()
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            dismiss()
            return true
        }
        return false
    }

    private func installMonitor() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, self.isVisible else { return event }
                if let item = self.list.item(at: event) {
                    if event.type == .leftMouseDown {
                        self.onPick?(item)
                        self.dismiss()
                        return nil
                    }
                    return event
                }
                if self.anchorContains(event) {
                    return event
                }
                self.dismiss()
                return event
            }
        }
    }

    private func anchorContains(_ event: NSEvent) -> Bool {
        guard let anchor, let window = event.window, window === anchor.window else { return false }
        let local = anchor.convert(event.locationInWindow, from: nil)
        return anchor.bounds.contains(local)
    }

    private func position(anchor: NSView, host: NSView) {
        let anchorRect = anchor.convert(anchor.bounds, to: host)
        let height = list.preferredHeight
        var frame = NSRect(x: anchorRect.minX, y: anchorRect.minY - height - 4, width: anchorRect.width, height: height)
        if frame.minY < 8 {
            frame.origin.y = anchorRect.maxY + 4
        }
        let limit = host.bounds.insetBy(dx: 8, dy: 8)
        if frame.maxX > limit.maxX {
            frame.origin.x = max(limit.minX, limit.maxX - frame.width)
        }
        if frame.minX < limit.minX {
            frame.origin.x = limit.minX
        }
        list.frame = frame
    }
}

@MainActor
final class SuggestionListView: NSView {
    private struct RowMark {
        var image: NSImage?
        var letter: String
        var hex: String
    }

    private var items: [HistorySuggestion] = []
    private var marks: [RowMark] = []
    private var query = ""
    private var selectedIndex: Int?
    private let rowHeight: CGFloat = 28

    var selectedItem: HistorySuggestion? {
        guard let selectedIndex, items.indices.contains(selectedIndex) else { return nil }
        return items[selectedIndex]
    }

    var preferredHeight: CGFloat {
        CGFloat(max(items.count, 1)) * rowHeight
    }

    func apply(_ items: [HistorySuggestion], query: String) {
        let previous = selectedItem?.url
        self.items = items
        self.query = query
        marks = items.map(Self.mark(for:))
        if let previous, let index = items.firstIndex(where: { $0.url == previous }) {
            selectedIndex = index
        } else {
            selectedIndex = nil
        }
        needsDisplay = true
    }

    func moveSelection(by delta: Int) {
        guard !items.isEmpty else { return }
        let next: Int
        if let selectedIndex {
            next = min(max(selectedIndex + delta, 0), items.count - 1)
        } else {
            next = delta >= 0 ? 0 : items.count - 1
        }
        selectedIndex = next
        needsDisplay = true
    }

    func item(at event: NSEvent) -> HistorySuggestion? {
        guard let window = event.window, window === self.window else { return nil }
        let local = convert(event.locationInWindow, from: nil)
        guard bounds.contains(local) else { return nil }
        let index = rowIndex(at: local)
        guard items.indices.contains(index) else { return nil }
        return items[index]
    }

    override func draw(_ dirtyRect: NSRect) {
        let background = NSBezierPath(roundedRect: bounds, xRadius: MonoMetrics.urlRadius, yRadius: MonoMetrics.urlRadius)
        Theme.field.setFill()
        background.fill()
        Theme.fieldLine.setStroke()
        background.lineWidth = 1
        background.stroke()

        for (index, item) in items.enumerated() {
            let row = rowRect(index)
            if index == selectedIndex {
                Theme.accent.withAlphaComponent(0.18).setFill()
                NSBezierPath(roundedRect: row.insetBy(dx: 4, dy: 2), xRadius: 6, yRadius: 6).fill()
            }
            drawRow(item, mark: marks.indices.contains(index) ? marks[index] : nil, in: row)
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    private func rowRect(_ index: Int) -> NSRect {
        // AppKit views are not flipped: row 0 is the top of the list.
        let y = bounds.height - CGFloat(index + 1) * rowHeight
        return NSRect(x: 0, y: y, width: bounds.width, height: rowHeight)
    }

    private func rowIndex(at point: NSPoint) -> Int {
        guard rowHeight > 0 else { return 0 }
        let fromTop = bounds.height - point.y
        return Int(fromTop / rowHeight)
    }

    private static func mark(for item: HistorySuggestion) -> RowMark {
        let host = AddressFormatting.host(of: item.url)
        let title = item.title.isEmpty ? host : item.title
        let image: NSImage?
        if let page = URL(string: item.url), let pageHost = page.host, !pageHost.isEmpty {
            image = FaviconService.shared.cachedImage(forHost: pageHost)
        } else {
            image = nil
        }
        return RowMark(
            image: image,
            letter: SiteBadge.letter(forTitle: title.isEmpty ? item.url : title),
            hex: SiteBadge.colorHex(forHost: host)
        )
    }

    private func drawRow(_ item: HistorySuggestion, mark: RowMark?, in row: NSRect) {
        let pad: CGFloat = 12
        let gap: CGFloat = 8
        let iconSide: CGFloat = 16
        let iconRect = NSRect(x: row.minX + pad, y: row.midY - iconSide / 2, width: iconSide, height: iconSide)
        drawIcon(mark, in: iconRect)

        let host = AddressFormatting.host(of: item.url)
        let title = item.title.isEmpty ? host : item.title
        let hostText = highlighted(
            host,
            font: Theme.tabularMono(size: 11),
            emphasis: Theme.tabularMono(size: 11, weight: .semibold),
            color: Theme.mute
        )
        let titleText = highlighted(
            title,
            font: Theme.font(size: 13),
            emphasis: Theme.font(size: 13, weight: .semibold),
            color: Theme.text
        )
        let hostSize = hostText.size()
        let right = row.maxX - pad
        var hostWidth = ceil(hostSize.width)
        let markSide: CGFloat = 11
        let markGap: CGFloat = 4
        let bookmarkWidth = item.isBookmark ? markSide + markGap : 0
        let titleX = iconRect.maxX + gap
        let minTitle: CGFloat = 24
        let maxHost = max(0, right - titleX - gap - bookmarkWidth - minTitle)
        hostWidth = min(hostWidth, maxHost)
        let hostX = right - hostWidth
        let bookmarkX = hostX - bookmarkWidth
        let titleWidth = max(0, bookmarkX - gap - titleX)
        if item.isBookmark {
            drawBookmark(in: NSRect(x: bookmarkX, y: row.midY - markSide / 2, width: markSide, height: markSide))
        }
        let titleRect = NSRect(x: titleX, y: row.midY - titleText.size().height / 2, width: titleWidth, height: titleText.size().height)
        let hostRect = NSRect(x: hostX, y: row.midY - hostSize.height / 2, width: hostWidth, height: hostSize.height)
        titleText.draw(with: titleRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        hostText.draw(with: hostRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    private func drawIcon(_ mark: RowMark?, in iconRect: NSRect) {
        guard let mark else { return }
        if let image = mark.image {
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: iconRect, xRadius: 4, yRadius: 4).addClip()
            image.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1)
            NSGraphicsContext.restoreGraphicsState()
            return
        }
        let badge = LetterBadgeView(frame: NSRect(x: 0, y: 0, width: iconRect.width, height: iconRect.height))
        badge.letter = mark.letter
        badge.hex = mark.hex
        badge.cornerRadius = 4
        badge.fontSize = 10
        NSGraphicsContext.saveGraphicsState()
        let shift = NSAffineTransform()
        shift.translateX(by: iconRect.minX, yBy: iconRect.minY)
        shift.concat()
        badge.draw(badge.bounds)
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawBookmark(in rect: NSRect) {
        guard let symbol = NSImage(systemSymbolName: "bookmark", accessibilityDescription: nil) else { return }
        let point = NSImage.SymbolConfiguration(pointSize: 11, weight: .regular)
        let palette = NSImage.SymbolConfiguration(paletteColors: [Theme.mute])
        let image = symbol.withSymbolConfiguration(point.applying(palette)) ?? symbol
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
    }

    private func highlighted(_ text: String, font: NSFont, emphasis: NSFont, color: NSColor) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color
        ])
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !needle.isEmpty {
            var search = text.startIndex
            while search < text.endIndex,
                  let found = text.range(of: needle, options: [.caseInsensitive], range: search..<text.endIndex) {
                result.addAttributes([
                    .font: emphasis,
                    .foregroundColor: Theme.accent
                ], range: NSRange(found, in: text))
                search = found.upperBound
            }
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        result.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: result.length))
        return result
    }
}
