import AppKit

// MARK: - Edge resizing

/// An invisible strip along one edge (or corner) of the borderless widget.
/// Dragging it resizes the window while keeping the opposite edge fixed.
final class EdgeResizeView: NSView {
    enum Edge {
        case left, right, top, bottom
        case topLeft, topRight, bottomLeft, bottomRight
    }

    let edge: Edge
    var onEnd: (() -> Void)?

    private var startFrame: NSRect = .zero
    private var startMouse: NSPoint = .zero
    private var resizing = false

    init(edge: Edge) {
        self.edge = edge
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        let cursor: NSCursor
        switch edge {
        case .left, .right:
            cursor = .resizeLeftRight
        case .top, .bottom:
            cursor = .resizeUpDown
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            cursor = .crosshair
        }
        addCursorRect(bounds, cursor: cursor)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        startFrame = window.frame
        startMouse = NSEvent.mouseLocation
        resizing = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard resizing, let window else { return }
        let current = NSEvent.mouseLocation
        let dx = current.x - startMouse.x
        let dy = current.y - startMouse.y

        let minWidth = window.minSize.width
        let minHeight = window.minSize.height
        let maxWidth = window.maxSize.width
        let maxHeight = window.maxSize.height

        var frame = startFrame
        let movesLeft: Bool = edge == .left || edge == .topLeft || edge == .bottomLeft
        let movesRight: Bool = edge == .right || edge == .topRight || edge == .bottomRight
        let movesTop: Bool = edge == .top || edge == .topLeft || edge == .topRight
        let movesBottom: Bool = edge == .bottom || edge == .bottomLeft || edge == .bottomRight

        if movesLeft {
            let newWidth = min(max(startFrame.width - dx, minWidth), maxWidth)
            frame.origin.x = startFrame.maxX - newWidth
            frame.size.width = newWidth
        } else if movesRight {
            frame.size.width = min(max(startFrame.width + dx, minWidth), maxWidth)
        }

        if movesBottom {
            let newHeight = min(max(startFrame.height - dy, minHeight), maxHeight)
            frame.origin.y = startFrame.maxY - newHeight
            frame.size.height = newHeight
        } else if movesTop {
            frame.origin.y = startFrame.origin.y
            frame.size.height = min(max(startFrame.height + dy, minHeight), maxHeight)
        }

        window.setFrame(frame, display: true)
    }

    override func mouseUp(with event: NSEvent) {
        guard resizing else { return }
        resizing = false
        onEnd?()
    }
}

// MARK: - Always-visible scroll indicator

/// A slim, always-visible timeline-style scroll bar that mirrors the widget's
/// scroll offset and can also be dragged directly.
final class ScrollIndicatorView: FlippedView {
    weak var scrollView: NSScrollView?
    var onScroll: ((CGFloat) -> Void)?

    private var contentHeight: CGFloat = 0
    private var pageHeight: CGFloat = 0
    private var scrollOffset: CGFloat = 0
    private var thumbRect: NSRect = .zero
    private var draggingThumb = false
    private var dragOffset: CGFloat = 0
    private var hovering = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func update(contentHeight: CGFloat, pageHeight: CGFloat, scrollOffset: CGFloat) {
        self.contentHeight = contentHeight
        self.pageHeight = pageHeight
        self.scrollOffset = scrollOffset
        recalculateThumb()
        let scrollable = contentHeight > pageHeight + 1 && bounds.height > 20
        isHidden = !scrollable
        needsDisplay = true
    }

    private func recalculateThumb() {
        let trackHeight = bounds.height
        guard contentHeight > pageHeight + 1, trackHeight > 0 else {
            thumbRect = .zero
            return
        }
        let ratio = min(max(pageHeight / contentHeight, 0), 1)
        let thumbHeight = max(38, min(trackHeight, trackHeight * ratio))
        let maxOffset = max(1, contentHeight - pageHeight)
        let progress = min(max(scrollOffset / maxOffset, 0), 1)
        let y = progress * (trackHeight - thumbHeight)
        thumbRect = NSRect(x: 0, y: y, width: bounds.width, height: thumbHeight)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !thumbRect.isEmpty else { return }
        let dark = Palette.isDark(effectiveAppearance)

        let track = NSBezierPath(roundedRect: bounds, xRadius: bounds.width / 2, yRadius: bounds.width / 2)
        NSColor.black.withAlphaComponent(dark ? 0.28 : 0.18).setFill()
        track.fill()

        let thumb = NSBezierPath(roundedRect: thumbRect, xRadius: thumbRect.width / 2, yRadius: thumbRect.width / 2)
        let alpha: CGFloat
        if draggingThumb || hovering {
            alpha = dark ? 0.48 : 0.58
        } else {
            alpha = dark ? 0.34 : 0.42
        }
        NSColor.white.withAlphaComponent(alpha).setFill()
        thumb.fill()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        needsDisplay = true
    }

    override func scrollWheel(with event: NSEvent) {
        scrollView?.scrollWheel(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        recalculateThumb()
        guard !thumbRect.isEmpty else { return }

        if thumbRect.contains(point) {
            draggingThumb = true
            dragOffset = point.y - thumbRect.minY
        } else {
            draggingThumb = true
            dragOffset = thumbRect.height / 2
            scrollThumb(to: point.y - dragOffset)
        }
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard draggingThumb else { return }
        let point = convert(event.locationInWindow, from: nil)
        scrollThumb(to: point.y - dragOffset)
    }

    override func mouseUp(with event: NSEvent) {
        draggingThumb = false
        needsDisplay = true
    }

    private func scrollThumb(to originY: CGFloat) {
        let trackHeight = bounds.height
        guard contentHeight > pageHeight + 1, trackHeight > thumbRect.height else { return }
        let clampedY = min(max(originY, 0), trackHeight - thumbRect.height)
        let progress = clampedY / (trackHeight - thumbRect.height)
        let maxOffset = contentHeight - pageHeight
        let offset = progress * maxOffset
        scrollOffset = offset
        recalculateThumb()
        needsDisplay = true
        onScroll?(offset)
    }
}
