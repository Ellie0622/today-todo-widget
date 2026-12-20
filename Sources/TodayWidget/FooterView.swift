import AppKit

@MainActor
final class FooterView: FlippedView, NSTextFieldDelegate {
    static let height: CGFloat = 133

    private let store: Store

    private let segmentContainer = FlippedView()
    private let workButton = SegmentButton(kind: .work)
    private let lifeButton = SegmentButton(kind: .life)
    private let settingsButton = SettingsButton()
    private let inputContainer = FlippedView()
    private let inputField = NSTextField()
    private let addButton = AddButton()
    private var settingsPopover: NSPopover?

    var onTaskAdded: ((TaskListKind) -> Void)?
    var onExternalSubmit: (() -> Void)?

    /// True when a subtask entry field currently contains text. The main plus
    /// button then submits that subtask instead of being disabled.
    var externalDraftAvailable = false {
        didSet {
            guard oldValue != externalDraftAvailable else { return }
            updateAddState()
        }
    }

    init(store: Store) {
        self.store = store
        super.init(frame: .zero)

        for button in [workButton, lifeButton] {
            button.target = self
            button.action = #selector(segmentClicked(_:))
            segmentContainer.addSubview(button)
        }
        segmentContainer.wantsLayer = true
        segmentContainer.layer?.cornerRadius = 13
        segmentContainer.layer?.masksToBounds = true
        addSubview(segmentContainer)

        inputContainer.wantsLayer = true
        inputContainer.layer?.cornerRadius = 13
        inputContainer.layer?.masksToBounds = true

        inputField.isBordered = false
        inputField.drawsBackground = false
        inputField.focusRingType = .none
        inputField.font = Fonts.system(store.bodyTextSize.fontSize, .regular)
        inputField.textColor = Palette.primaryText
        inputField.isEditable = true
        inputField.isSelectable = true
        inputField.maximumNumberOfLines = 1
        inputField.cell?.usesSingleLineMode = true
        inputField.cell?.isScrollable = true
        inputField.cell?.wraps = false
        inputField.cell?.lineBreakMode = .byTruncatingTail
        inputField.delegate = self
        inputField.setAccessibilityLabel("新待办")
        inputContainer.addSubview(inputField)
        addSubview(inputContainer)

        addButton.onActivate = { [weak self] in self?.submitTask() }
        addSubview(addButton)

        settingsButton.onClick = { [weak self] in self?.showSettingsPopover() }
        addSubview(settingsButton)

        refreshSegments()
        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Refresh

    private func refreshSegments() {
        workButton.isSelected = store.selectedList == .work
        lifeButton.isSelected = store.selectedList == .life
        addButton.toolTip = "添加待办到 \(store.selectedList.title)"
        addButton.setAccessibilityLabel("添加待办到 \(store.selectedList.title)")
        updateAddState()
    }

    private var ownText: String {
        inputField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canAdd: Bool {
        !ownText.isEmpty || externalDraftAvailable
    }

    private func updateAddState() {
        addButton.enabledLook = canAdd
        if ownText.isEmpty && externalDraftAvailable {
            addButton.toolTip = "添加子待办"
            addButton.setAccessibilityLabel("添加子待办")
        } else {
            addButton.toolTip = "添加待办到 \(store.selectedList.title)"
            addButton.setAccessibilityLabel("添加待办到 \(store.selectedList.title)")
        }
        addButton.applyAppearance()
    }

    func applyAppearance() {
        let dark = Palette.isDark(effectiveAppearance)

        segmentContainer.layer?.backgroundColor = Palette.segmentTrack(dark: dark).cgColor
        inputContainer.layer?.backgroundColor = Palette.fieldFill(dark: dark).cgColor

        let focused = window?.firstResponder === inputField
        inputContainer.layer?.borderWidth = focused ? 1.3 : 0
        inputContainer.layer?.borderColor = Palette.accent.withAlphaComponent(0.55).cgColor

        inputField.textColor = Palette.primaryText
        inputField.font = Fonts.system(store.bodyTextSize.fontSize, .regular)
        inputField.placeholderAttributedString = NSAttributedString(
            string: "Add a task...",
            attributes: [
                .font: Fonts.system(store.bodyTextSize.fontSize, .regular),
                .foregroundColor: Palette.placeholderText
            ]
        )

        workButton.applyAppearance()
        lifeButton.applyAppearance()
        settingsButton.applyAppearance()
        settingsButton.toolTip = "显示设置：正文字号、背景透明度"
        settingsButton.setAccessibilityLabel("显示设置")
        addButton.applyAppearance()
        needsLayout = true
    }

    // MARK: Layout

    override func layout() {
        super.layout()
        let width = bounds.width

        segmentContainer.frame = NSRect(x: 16, y: 13, width: 164, height: 44)
        workButton.frame = NSRect(x: 3, y: 3, width: 79, height: 38)
        lifeButton.frame = NSRect(x: 82, y: 3, width: 79, height: 38)
        settingsButton.frame = NSRect(x: max(0, width - 16 - 48), y: 16, width: 48, height: 38)

        let inputY: CGFloat = 69
        let buttonSize: CGFloat = 48
        let buttonX = width - 16 - buttonSize
        addButton.frame = NSRect(x: buttonX, y: inputY, width: buttonSize, height: buttonSize)
        let inputWidth = max(0, buttonX - 10 - 16)
        inputContainer.frame = NSRect(x: 16, y: inputY, width: inputWidth, height: 48)

        let fieldHeight = max(CGFloat(22), store.bodyTextSize.fontSize + 6)
        inputField.frame = NSRect(
            x: 14,
            y: (48 - fieldHeight) / 2,
            width: max(0, inputWidth - 28),
            height: fieldHeight
        )
    }

    // MARK: Actions

    @objc private func segmentClicked(_ sender: SegmentButton) {
        store.selectedList = sender.kind
        refreshSegments()
        applyAppearance()
    }

    private func showSettingsPopover() {
        if let settingsPopover, settingsPopover.isShown {
            settingsPopover.close()
            return
        }

        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = SettingsPopoverViewController(store: store)
        popover.show(relativeTo: settingsButton.bounds, of: settingsButton, preferredEdge: .minY)
        settingsPopover = popover
    }

    private func submitTask() {
        let title = ownText
        if title.isEmpty {
            if externalDraftAvailable {
                onExternalSubmit?()
            }
            return
        }
        let list = store.selectedList

        inputField.stringValue = ""
        updateAddState()
        applyAppearance()

        _ = store.addTask(title, to: list)
        onTaskAdded?(list)

        window?.makeFirstResponder(inputField)
    }

    // MARK: Text field delegate

    func controlTextDidChange(_ obj: Notification) {
        updateAddState()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            submitTask()
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            inputField.stringValue = ""
            updateAddState()
            return true
        }
        return false
    }

    func controlTextDidBeginEditing(_ obj: Notification) {
        applyAppearance()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        applyAppearance()
    }
}
