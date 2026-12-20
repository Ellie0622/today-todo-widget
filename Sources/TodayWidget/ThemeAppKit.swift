import AppKit

// MARK: - Palette

enum Palette {
    static let accentBright = NSColor(srgbRed: 0.56, green: 0.97, blue: 0.47, alpha: 1)
    static let accent = NSColor(srgbRed: 0.47, green: 0.93, blue: 0.40, alpha: 1)
    static let accentDeep = NSColor(srgbRed: 0.26, green: 0.76, blue: 0.29, alpha: 1)
    static let closeRed = NSColor(srgbRed: 0.94, green: 0.27, blue: 0.24, alpha: 0.95)
    static let percentGreen = NSColor(srgbRed: 0.37, green: 0.83, blue: 0.31, alpha: 1)

    static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    // Desktop widgets stay vibrantly readable in both appearances: the glass
    // backdrop adapts to Light/Dark, while text keeps the bright widget look.
    static let primaryText = NSColor(calibratedWhite: 0.98, alpha: 0.97)
    static let secondaryText = NSColor(calibratedWhite: 1.0, alpha: 0.67)
    static let tertiaryText = NSColor(calibratedWhite: 1.0, alpha: 0.43)
    static let placeholderText = NSColor(calibratedWhite: 1.0, alpha: 0.38)
    static let accentText = percentGreen

    // Layer colors are resolved explicitly for the current appearance.
    static func hairline(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.085 : 0.10)
    }

    static func panelTintTop(dark: Bool) -> NSColor {
        NSColor.black.withAlphaComponent(dark ? 0.26 : 0.16)
    }

    static func panelTintBottom(dark: Bool) -> NSColor {
        NSColor.black.withAlphaComponent(dark ? 0.10 : 0.05)
    }

    static func panelBorder(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.13 : 0.17)
    }

    static func progressTrack(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.15 : 0.18)
    }

    static func progressColors(dark: Bool) -> [NSColor] {
        [
            NSColor(srgbRed: 0.47, green: 0.90, blue: 0.38, alpha: 1),
            NSColor(srgbRed: 0.38, green: 0.82, blue: 0.31, alpha: 1),
            NSColor(srgbRed: 0.19, green: 0.64, blue: 0.23, alpha: 1)
        ]
    }

    static func iconButtonFill(active: Bool, hovering: Bool, dark: Bool) -> NSColor {
        if active { return accentDeep.withAlphaComponent(0.90) }
        let alpha: CGFloat
        if dark {
            alpha = hovering ? 0.16 : 0.085
        } else {
            alpha = hovering ? 0.19 : 0.105
        }
        return NSColor.white.withAlphaComponent(alpha)
    }

    static func checkboxStroke(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.56 : 0.62)
    }

    static func cardFill(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.058 : 0.08)
    }

    static func cardBorder(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.045 : 0.065)
    }

    static func fieldFill(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.075 : 0.10)
    }

    static func subFieldFill(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.075 : 0.10)
    }

    static func segmentTrack(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.085 : 0.11)
    }

    static func segmentSelected(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.16 : 0.22)
    }

    static func menuHover(dark: Bool) -> NSColor {
        NSColor.white.withAlphaComponent(dark ? 0.09 : 0.12)
    }

    static func addButtonFill(enabled: Bool, dark: Bool) -> NSColor {
        if enabled { return accentDeep.withAlphaComponent(0.94) }
        return accentDeep.withAlphaComponent(dark ? 0.26 : 0.18)
    }
}

// MARK: - Fonts and labels

enum Fonts {
    static func system(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        NSFont.systemFont(ofSize: size, weight: weight)
    }

    static func rounded(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded),
              let font = NSFont(descriptor: descriptor, size: size) else {
            return base
        }
        return font
    }
}

enum Make {
    static func label(
        _ text: String = "",
        font: NSFont,
        color: NSColor = Palette.primaryText,
        alignment: NSTextAlignment = .left
    ) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = font
        label.textColor = color
        label.alignment = alignment
        label.isEditable = false
        label.isSelectable = false
        label.isBordered = false
        label.drawsBackground = false
        label.focusRingType = .none
        label.maximumNumberOfLines = 1
        label.cell?.usesSingleLineMode = true
        label.cell?.lineBreakMode = .byTruncatingTail
        label.cell?.truncatesLastVisibleLine = true
        return label
    }

    static func attributed(
        _ text: String,
        font: NSFont,
        color: NSColor,
        kern: CGFloat = 0,
        alignment: NSTextAlignment = .left,
        lineBreakMode: NSLineBreakMode = .byTruncatingTail,
        strikethrough: Bool = false
    ) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = lineBreakMode

        var attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .kern: kern,
            .paragraphStyle: paragraph
        ]
        if strikethrough {
            attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue | NSUnderlineStyle.thick.rawValue
            attributes[.strikethroughColor] = NSColor.white
        }
        return NSAttributedString(string: text, attributes: attributes)
    }

    static func symbol(_ name: String, pointSize: CGFloat = 14, weight: NSFont.Weight = .semibold) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration)
        image?.isTemplate = true
        return image
    }
}

// MARK: - Basic views

class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

final class HairlineView: NSView {
    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let dark = Palette.isDark(effectiveAppearance)
        Palette.hairline(dark: dark).setFill()
        bounds.fill()
    }
}

// MARK: - Glass panel

final class PanelBackgroundView: NSView {
    private let effectView = NSVisualEffectView()
    private var glassView: NSView?
    let overlay = PanelOverlayView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        if #available(macOS 26.0, *) {
            // The same real glass material that desktop widgets use on newer macOS.
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = 34
            let container = NSView()
            container.autoresizingMask = [.width, .height]
            glass.contentView = container
            addSubview(glass)
            glassView = glass
        } else {
            // Older systems keep the rich dark HUD glass so the white widget
            // typography stays consistent.
            effectView.material = .hudWindow
            effectView.blendingMode = .behindWindow
            effectView.state = .active
            effectView.isEmphasized = false
            addSubview(effectView)
        }

        overlay.wantsLayer = false
        addSubview(overlay)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        if let glassView {
            glassView.frame = bounds
        } else {
            effectView.frame = bounds
        }
        overlay.frame = bounds
    }
}

final class PanelOverlayView: NSView {
    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let dark = Palette.isDark(effectiveAppearance)
        let shape = NSBezierPath(
            roundedRect: NSInsetRect(bounds, 0.5, 0.5),
            xRadius: 33.5,
            yRadius: 33.5
        )

        NSGraphicsContext.saveGraphicsState()
        shape.addClip()

        let midX = bounds.midX
        NSGradient(
            starting: Palette.panelTintTop(dark: dark),
            ending: Palette.panelTintBottom(dark: dark)
        )?.draw(
            from: NSPoint(x: midX, y: bounds.minY),
            to: NSPoint(x: midX, y: bounds.maxY),
            options: []
        )

        NSGraphicsContext.restoreGraphicsState()

        Palette.panelBorder(dark: dark).setStroke()
        shape.lineWidth = 1
        shape.stroke()

        // A very subtle inner highlight along the top edge.
        let highlight = NSBezierPath()
        highlight.move(to: NSPoint(x: 34, y: 1.2))
        highlight.line(to: NSPoint(x: bounds.maxX - 34, y: 1.2))
        NSColor.white.withAlphaComponent(dark ? 0.12 : 0.20).setStroke()
        highlight.lineWidth = 0.8
        highlight.stroke()
    }
}

// MARK: - Progress bar

final class ProgressBarView: NSView {
    var progress: Double = 0 {
        didSet { needsDisplay = true }
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let dark = Palette.isDark(effectiveAppearance)
        let track = NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        Palette.progressTrack(dark: dark).setFill()
        track.fill()

        let width = bounds.width * CGFloat(min(max(progress, 0), 1))
        guard width > 0.5 else { return }

        let fillRect = NSRect(x: 0, y: 0, width: width, height: bounds.height)
        let corner = min(bounds.height / 2, width / 2)
        let fillPath = NSBezierPath(roundedRect: fillRect, xRadius: corner, yRadius: corner)

        NSGraphicsContext.saveGraphicsState()
        fillPath.addClip()
        let colors = Palette.progressColors(dark: dark)
        NSGradient(colors: colors)?.draw(
            from: NSPoint(x: 0, y: bounds.midY),
            to: NSPoint(x: bounds.width, y: bounds.midY),
            options: []
        )
        NSGraphicsContext.restoreGraphicsState()
    }
}

// MARK: - Buttons

final class CircleIconButton: NSButton {
    var isActive = false {
        didSet { applyAppearance() }
    }
    var symbolName: String {
        didSet { applySymbol() }
    }
    let activeFillColor: NSColor
    private var hovering = false
    private var trackingArea: NSTrackingArea?

    init(symbolName: String, active: Bool = false, tooltip: String, activeFillColor: NSColor = Palette.accentDeep) {
        self.symbolName = symbolName
        self.isActive = active
        self.activeFillColor = activeFillColor
        super.init(frame: .zero)

        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        imagePosition = .imageOnly
        imageScaling = .scaleNone
        focusRingType = .none
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        toolTip = tooltip
        setAccessibilityLabel(tooltip)
        applySymbol()
        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 24, height: 24)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        applyAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        applyAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
    }

    private func applySymbol() {
        image = Make.symbol(symbolName, pointSize: 10.5, weight: .semibold)
    }

    func applyAppearance() {
        let dark = Palette.isDark(effectiveAppearance)
        if isActive {
            layer?.backgroundColor = activeFillColor.withAlphaComponent(hovering ? 1.0 : 0.92).cgColor
        } else {
            layer?.backgroundColor = Palette.iconButtonFill(active: false, hovering: hovering, dark: dark).cgColor
        }
        contentTintColor = isActive ? .white : Palette.primaryText
    }
}

final class CheckboxButton: NSButton {
    var isChecked = false {
        didSet {
            needsDisplay = true
            setAccessibilityValue(isChecked ? "已完成" : "未完成")
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        imagePosition = .noImage
        focusRingType = .none
        wantsLayer = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 25, height: 25)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = Palette.isDark(effectiveAppearance)
        let inset: CGFloat = 0.9
        let rect = bounds.insetBy(dx: inset, dy: inset)
        let radius = bounds.width * 0.28
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        if isChecked {
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowBlurRadius = 5
            shadow.shadowOffset = NSSize(width: 0, height: -2)
            shadow.shadowColor = Palette.accentDeep.withAlphaComponent(0.30)
            shadow.set()
            if let gradient = NSGradient(colors: [Palette.accentBright, Palette.accentDeep]) {
                gradient.draw(in: path, angle: -55)
            } else {
                Palette.accentDeep.setFill()
                path.fill()
            }
            NSGraphicsContext.restoreGraphicsState()

            let check = NSBezierPath()
            check.move(to: NSPoint(x: bounds.width * 0.27, y: bounds.height * 0.54))
            check.line(to: NSPoint(x: bounds.width * 0.43, y: bounds.height * 0.70))
            check.line(to: NSPoint(x: bounds.width * 0.74, y: bounds.height * 0.34))
            check.lineWidth = 2.5
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            NSColor.white.setStroke()
            check.stroke()
        } else {
            Palette.checkboxStroke(dark: dark).setStroke()
            path.lineWidth = 2
            path.stroke()
        }
    }
}

final class SegmentButton: NSButton {
    let kind: TaskListKind
    var isSelected = false {
        didSet { applyAppearance() }
    }
    private var hovering = false
    private var trackingArea: NSTrackingArea?

    init(kind: TaskListKind) {
        self.kind = kind
        super.init(frame: .zero)
        title = kind.title
        isBordered = false
        setButtonType(.momentaryChange)
        focusRingType = .none
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = false
        toolTip = "新待办会添加到 \(kind.title)"
        setAccessibilityLabel("添加到 \(kind.title)")
        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 79, height: 38)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        applyAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        applyAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
    }

    func applyAppearance() {
        let dark = Palette.isDark(effectiveAppearance)
        let background: NSColor
        if isSelected {
            background = Palette.segmentSelected(dark: dark)
        } else if hovering {
            background = Palette.menuHover(dark: dark)
        } else {
            background = .clear
        }
        layer?.backgroundColor = background.cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = isSelected ? (dark ? 0.16 : 0.13) : 0
        layer?.shadowRadius = isSelected ? 3 : 0
        layer?.shadowOffset = NSSize(width: 0, height: -1)

        let font = Fonts.system(15, .semibold)
        attributedTitle = Make.attributed(
            kind.title,
            font: font,
            color: isSelected ? Palette.primaryText : Palette.secondaryText,
            alignment: .center,
            lineBreakMode: .byClipping
        )
    }
}

final class SettingsButton: NSButton {
    var onClick: (() -> Void)?
    private var hovering = false
    private var trackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        focusRingType = .none
        image = Make.symbol("gearshape", pointSize: 16, weight: .medium)
        imagePosition = .imageOnly
        imageScaling = .scaleNone
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        target = self
        action = #selector(clicked)
        toolTip = "显示设置：正文字号、背景透明度"
        setAccessibilityLabel("显示设置")
        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 48, height: 38)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    @objc private func clicked() {
        onClick?()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        applyAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        applyAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
    }

    func applyAppearance() {
        let dark = Palette.isDark(effectiveAppearance)
        contentTintColor = hovering ? Palette.primaryText : Palette.secondaryText
        layer?.backgroundColor = Palette.iconButtonFill(active: false, hovering: hovering, dark: dark).cgColor
    }
}

final class MenuDotsButton: NSButton {
    private var hovering = false
    private var trackingArea: NSTrackingArea?
    var onActivate: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        focusRingType = .none
        image = Make.symbol("ellipsis", pointSize: 17, weight: .heavy)
        imagePosition = .imageOnly
        contentTintColor = Palette.primaryText
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.masksToBounds = true
        target = self
        action = #selector(clicked)
        toolTip = "更多（添加子待办 / 删除）"
        setAccessibilityLabel("更多")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    @objc private func clicked() {
        onActivate?()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        applyAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        applyAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
    }

    func applyAppearance() {
        let dark = Palette.isDark(effectiveAppearance)
        contentTintColor = Palette.primaryText
        layer?.backgroundColor = hovering ? Palette.menuHover(dark: dark).cgColor : NSColor.clear.cgColor
    }
}

final class AddButton: NSButton {
    var enabledLook = false {
        didSet { applyAppearance() }
    }
    var onActivate: (() -> Void)?
    private var hovering = false
    private var trackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        focusRingType = .none
        image = Make.symbol("plus", pointSize: 20, weight: .semibold)
        imagePosition = .imageOnly
        wantsLayer = true
        layer?.cornerRadius = 13
        layer?.masksToBounds = true
        target = self
        action = #selector(clicked)
        toolTip = "添加待办"
        setAccessibilityLabel("添加待办")
        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    @objc private func clicked() {
        onActivate?()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        applyAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        applyAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
    }

    func applyAppearance() {
        let dark = Palette.isDark(effectiveAppearance)
        var fill = Palette.addButtonFill(enabled: enabledLook, dark: dark)
        if enabledLook && hovering {
            fill = Palette.accentDeep.withAlphaComponent(1)
        }
        layer?.backgroundColor = fill.cgColor
        contentTintColor = enabledLook ? .white : Palette.accentText
        layer?.shadowColor = Palette.accentDeep.cgColor
        layer?.shadowOpacity = enabledLook ? 0.28 : 0
        layer?.shadowRadius = enabledLook ? 7 : 0
        layer?.shadowOffset = NSSize(width: 0, height: -2)
    }
}

final class PlainButton: NSButton {
    var onClick: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        focusRingType = .none
        target = self
        action = #selector(clicked)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    @objc private func clicked() {
        onClick?()
    }
}

// MARK: - Header drag / window resize

final class HeaderDragView: NSView {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
