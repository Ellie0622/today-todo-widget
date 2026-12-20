import AppKit

@MainActor
class DocumentRowView: FlippedView {
    let separator = HairlineView()

    var rowHeight: CGFloat { 52 }
    var separatorInset: CGFloat { 48 }

    var showsSeparator = false {
        didSet { separator.isHidden = !showsSeparator }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        separator.isHidden = true
        addSubview(separator)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func layoutRow(width: CGFloat) {
        separator.frame = NSRect(
            x: separatorInset,
            y: rowHeight - 1,
            width: max(0, width - separatorInset),
            height: 1
        )
    }
}

/// A dedicated line so the overhang on both sides of the text can be exactly
/// controlled (text rendering trims leading/trailing whitespace, which made
/// the two sides of an attributed strike-through unequal).
final class StrikethroughLineView: NSView {
    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath()
        path.lineWidth = 2.0
        path.lineCapStyle = .round
        path.move(to: NSPoint(x: 1, y: bounds.midY))
        path.line(to: NSPoint(x: bounds.maxX - 1, y: bounds.midY))
        NSColor.white.setStroke()
        path.stroke()
    }
}

@MainActor
final class TaskRowView: DocumentRowView {
    let itemID: UUID
    let listKind: TaskListKind
    let isChild: Bool
    let title: String
    let isDone: Bool
    let fontSize: CGFloat

    var onToggle: (() -> Void)?
    var onDelete: (() -> Void)?
    var onAddSubtask: (() -> Void)?

    private let checkbox = CheckboxButton()
    private let titleLabel = Make.label(font: Fonts.system(18, .regular))
    private let strikethroughLine = StrikethroughLineView()
    private let menuButton = MenuDotsButton()

    override var separatorInset: CGFloat { isChild ? 80 : 48 }
    override var rowHeight: CGFloat { max(52, fontSize + 34) }

    init(item: TodoItem, isChild: Bool, listKind: TaskListKind, fontSize: CGFloat) {
        self.itemID = item.id
        self.listKind = listKind
        self.isChild = isChild
        self.title = item.title
        self.isDone = item.isDone
        self.fontSize = fontSize
        super.init(frame: .zero)

        titleLabel.font = Fonts.system(fontSize, .regular)

        checkbox.isChecked = item.isDone
        checkbox.target = self
        checkbox.action = #selector(toggleAction)
        let checkLabel = item.isDone ? "\(item.title)，已完成，点击标记为未完成" : "\(item.title)，未完成，点击标记为已完成"
        checkbox.setAccessibilityLabel(checkLabel)
        checkbox.toolTip = item.isDone ? "标记为未完成" : "标记为已完成"

        menuButton.onActivate = { [weak self] in self?.showMenu() }
        menuButton.setAccessibilityLabel(isChild ? "子待办更多操作" : "待办更多操作")
        menuButton.toolTip = isChild ? "更多（删除子待办）" : "更多（添加子待办 / 删除）"

        addSubview(checkbox)
        addSubview(titleLabel)
        addSubview(strikethroughLine)
        addSubview(menuButton)

        updateTitle()
        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }

    override func layoutRow(width: CGFloat) {
        super.layoutRow(width: width)
        let leading: CGFloat = isChild ? 45 : 13
        checkbox.frame = NSRect(x: leading, y: (rowHeight - 25) / 2, width: 25, height: 25)

        menuButton.frame = NSRect(x: width - 7 - 34, y: (rowHeight - 32) / 2, width: 34, height: 32)

        // Reserve an overhang of more than one character on each side of a
        // completed title. The line begins just a few points after the
        // checkbox, and the same overhang is applied on the right.
        let checkRight = leading + 25
        let lineStartGap: CGFloat = 4
        let overhang = oneCharacterWidth + 2
        let lineStartX = checkRight + lineStartGap
        let titleX = lineStartX + overhang
        // Keep a small clearance before the “…” button, while leaving enough
        // room for the right-hand line overhang without truncating typical titles.
        let titleWidth = max(0, menuButton.frame.minX - 4 - overhang - titleX)
        let titleHeight = fontSize + 6
        titleLabel.frame = NSRect(x: titleX, y: (rowHeight - titleHeight) / 2, width: titleWidth, height: titleHeight)
        titleLabel.cell?.lineBreakMode = .byTruncatingTail

        let naturalWidth = ceil(
            (title as NSString).size(
                withAttributes: [.font: Fonts.system(fontSize, .regular)]
            ).width
        )
        let visibleWidth = min(naturalWidth, titleWidth)
        strikethroughLine.isHidden = !isDone
        strikethroughLine.frame = NSRect(
            x: lineStartX,
            y: titleLabel.frame.midY + fontSize * 0.10 - 4,
            width: overhang + visibleWidth + overhang,
            height: 8
        )
    }

    private lazy var oneCharacterWidth: CGFloat = {
        ceil(
            ("字" as NSString).size(
                withAttributes: [.font: Fonts.system(fontSize, .regular)]
            ).width
        )
    }()

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
    }

    func applyAppearance() {
        updateTitle()
        checkbox.needsDisplay = true
        menuButton.applyAppearance()
    }

    private func updateTitle() {
        titleLabel.attributedStringValue = Make.attributed(
            title,
            font: Fonts.system(fontSize, .regular),
            color: isDone ? Palette.secondaryText : Palette.primaryText,
            lineBreakMode: .byTruncatingTail
        )
    }

    @objc private func toggleAction() {
        onToggle?()
    }

    @objc private func deleteAction() {
        onDelete?()
    }

    @objc private func addSubtaskAction() {
        onAddSubtask?()
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false

        if !isChild {
            let add = NSMenuItem(title: "添加子待办", action: #selector(addSubtaskAction), keyEquivalent: "")
            add.target = self
            add.image = Make.symbol("plus.circle", pointSize: 13, weight: .regular)
            menu.addItem(add)
            menu.addItem(.separator())
        }

        let remove = NSMenuItem(title: isChild ? "删除子待办" : "删除待办", action: #selector(deleteAction), keyEquivalent: "")
        remove.target = self
        remove.image = Make.symbol("trash", pointSize: 13, weight: .regular)
        menu.addItem(remove)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: menuButton)
    }
}

@MainActor
final class InlineSubtaskRowView: DocumentRowView, NSTextFieldDelegate {
    let parentID: UUID
    let fontSize: CGFloat
    let field = NSTextField()

    var onTextChange: ((String) -> Void)?
    var onSubmit: ((String) -> Void)?
    var onCancel: (() -> Void)?

    private let checkbox = CheckboxButton()
    private let fieldContainer = FlippedView()

    override var separatorInset: CGFloat { 80 }
    override var rowHeight: CGFloat { max(56, fontSize + 40) }

    init(parentID: UUID, initialText: String, fontSize: CGFloat) {
        self.parentID = parentID
        self.fontSize = fontSize
        super.init(frame: .zero)

        checkbox.isChecked = false
        checkbox.isEnabled = false
        checkbox.setAccessibilityLabel("新子待办")

        fieldContainer.wantsLayer = true
        fieldContainer.layer?.cornerRadius = 9
        fieldContainer.layer?.masksToBounds = true

        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = Fonts.system(fontSize, .regular)
        field.textColor = Palette.primaryText
        field.isEditable = true
        field.isSelectable = true
        field.maximumNumberOfLines = 1
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.cell?.lineBreakMode = .byTruncatingTail
        field.delegate = self
        field.stringValue = initialText
        field.setAccessibilityLabel("添加子待办")
        field.placeholderAttributedString = NSAttributedString(
            string: "Add a subtask...",
            attributes: [
                .font: Fonts.system(fontSize, .regular),
                .foregroundColor: Palette.placeholderText
            ]
        )

        fieldContainer.addSubview(field)
        addSubview(checkbox)
        addSubview(fieldContainer)

        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutRow(width: CGFloat) {
        super.layoutRow(width: width)
        checkbox.frame = NSRect(x: 45, y: (rowHeight - 25) / 2, width: 25, height: 25)
        let containerX: CGFloat = 45 + 25 + 12
        let containerWidth = max(CGFloat(0), width - containerX - 13)
        let containerHeight = max(CGFloat(38), fontSize + 20)
        let fieldHeight = max(CGFloat(22), fontSize + 5)
        fieldContainer.frame = NSRect(
            x: containerX,
            y: (rowHeight - containerHeight) / 2,
            width: containerWidth,
            height: containerHeight
        )
        field.frame = NSRect(
            x: 10,
            y: (containerHeight - fieldHeight) / 2,
            width: max(0, containerWidth - 20),
            height: fieldHeight
        )
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
    }

    func applyAppearance() {
        let dark = Palette.isDark(effectiveAppearance)
        checkbox.needsDisplay = true
        fieldContainer.layer?.backgroundColor = Palette.subFieldFill(dark: dark).cgColor
        fieldContainer.layer?.borderWidth = 1.1
        fieldContainer.layer?.borderColor = Palette.accent.withAlphaComponent(0.5).cgColor
        field.font = Fonts.system(fontSize, .regular)
        field.textColor = Palette.primaryText
        field.placeholderAttributedString = NSAttributedString(
            string: "Add a subtask...",
            attributes: [
                .font: Fonts.system(fontSize, .regular),
                .foregroundColor: Palette.placeholderText
            ]
        )
    }

    func controlTextDidChange(_ obj: Notification) {
        onTextChange?(field.stringValue)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            onSubmit?(field.stringValue)
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            onCancel?()
            return true
        }
        return false
    }
}
