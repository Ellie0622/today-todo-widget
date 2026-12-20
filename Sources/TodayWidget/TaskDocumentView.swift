import AppKit

@MainActor
final class TaskSectionView: FlippedView {
    let kind: TaskListKind
    let items: [TodoItem]
    let inlineParentID: UUID?
    let bodyFontSize: CGFloat

    var onToggle: ((UUID, TaskListKind) -> Void)?
    var onDelete: ((UUID, TaskListKind) -> Void)?
    var onBeginSubtask: ((UUID) -> Void)?
    var onInlineTextChange: ((String) -> Void)?
    var onInlineSubmit: ((UUID, String) -> Void)?
    var onInlineCancel: (() -> Void)?

    private(set) weak var inlineField: NSTextField?

    private let iconView = NSImageView()
    private let titleLabel = Make.label(font: Fonts.system(20, .bold))
    private let countLabel = Make.label(font: Fonts.system(16, .semibold), color: Palette.secondaryText, alignment: .right)
    private let cardView = FlippedView()
    private let emptyLabel = Make.label("No tasks yet", font: Fonts.system(15, .medium), color: Palette.tertiaryText, alignment: .center)

    private var rows: [DocumentRowView] = []

    init(kind: TaskListKind, items: [TodoItem], inlineParent: UUID?, inlineDraft: String, bodyFontSize: CGFloat) {
        self.kind = kind
        self.items = items
        self.inlineParentID = inlineParent
        self.bodyFontSize = bodyFontSize
        super.init(frame: .zero)

        iconView.image = Make.symbol(kind.symbolName, pointSize: 16.5, weight: .medium)
        iconView.imageScaling = .scaleProportionallyDown
        iconView.contentTintColor = Palette.primaryText
        titleLabel.stringValue = kind.title

        let counts = Self.leafCounts(items)
        countLabel.stringValue = "\(counts.done)/\(counts.total)"

        cardView.wantsLayer = true
        cardView.layer?.cornerRadius = 24
        cardView.layer?.masksToBounds = true

        addSubview(iconView)
        addSubview(titleLabel)
        addSubview(countLabel)
        addSubview(cardView)

        buildRows(inlineParent: inlineParent, inlineDraft: inlineDraft)

        if rows.isEmpty {
            cardView.addSubview(emptyLabel)
        }
        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildRows(inlineParent: UUID?, inlineDraft: String) {
        for parent in items {
            let parentRow = TaskRowView(item: parent, isChild: false, listKind: kind, fontSize: bodyFontSize)
            parentRow.onToggle = { [weak self] in self?.onToggle?(parent.id, self?.kind ?? .work) }
            parentRow.onDelete = { [weak self] in self?.onDelete?(parent.id, self?.kind ?? .work) }
            parentRow.onAddSubtask = { [weak self] in self?.onBeginSubtask?(parent.id) }
            rows.append(parentRow)

            for child in parent.children {
                let childRow = TaskRowView(item: child, isChild: true, listKind: kind, fontSize: bodyFontSize)
                childRow.onToggle = { [weak self] in self?.onToggle?(child.id, self?.kind ?? .work) }
                childRow.onDelete = { [weak self] in self?.onDelete?(child.id, self?.kind ?? .work) }
                rows.append(childRow)
            }

            if inlineParent == parent.id {
                let inlineRow = InlineSubtaskRowView(parentID: parent.id, initialText: inlineDraft, fontSize: bodyFontSize)
                inlineRow.onTextChange = { [weak self] text in self?.onInlineTextChange?(text) }
                inlineRow.onSubmit = { [weak self] text in self?.onInlineSubmit?(parent.id, text) }
                inlineRow.onCancel = { [weak self] in self?.onInlineCancel?() }
                inlineField = inlineRow.field
                rows.append(inlineRow)
            }
        }

        for (index, row) in rows.enumerated() {
            row.showsSeparator = index < rows.count - 1
            cardView.addSubview(row)
        }
    }

    /// A parent with children is a group; only childless items count.
    private static func leafCounts(_ items: [TodoItem]) -> (done: Int, total: Int) {
        var done = 0
        var total = 0
        for item in items {
            if item.children.isEmpty {
                total += 1
                if item.isDone { done += 1 }
            } else {
                let childCounts = leafCounts(item.children)
                done += childCounts.done
                total += childCounts.total
            }
        }
        return (done, total)
    }

    func applyAppearance() {
        let dark = Palette.isDark(effectiveAppearance)
        cardView.layer?.backgroundColor = Palette.cardFill(dark: dark).cgColor
        cardView.layer?.borderWidth = 1
        cardView.layer?.borderColor = Palette.cardBorder(dark: dark).cgColor

        iconView.contentTintColor = Palette.primaryText
        titleLabel.textColor = Palette.primaryText
        countLabel.textColor = Palette.secondaryText
        emptyLabel.textColor = Palette.tertiaryText

        for row in rows {
            if let taskRow = row as? TaskRowView {
                taskRow.applyAppearance()
            } else if let inlineRow = row as? InlineSubtaskRowView {
                inlineRow.applyAppearance()
            }
        }
    }

    /// Lays out the section and returns its full height (including the gap below).
    @discardableResult
    func layoutSection(width: CGFloat) -> CGFloat {
        iconView.frame = NSRect(x: 4, y: 11, width: 22, height: 18)
        titleLabel.frame = NSRect(x: 34, y: 6, width: 150, height: 28)
        countLabel.frame = NSRect(x: max(0, width - 4 - 70), y: 11, width: 70, height: 20)

        var cardHeight: CGFloat = 0
        if rows.isEmpty {
            cardHeight = 70
            emptyLabel.frame = NSRect(x: 0, y: (cardHeight - 20) / 2, width: width, height: 20)
        } else {
            for row in rows {
                row.frame = NSRect(x: 0, y: cardHeight, width: width, height: row.rowHeight)
                row.layoutRow(width: width)
                cardHeight += row.rowHeight
            }
        }

        cardView.frame = NSRect(x: 0, y: 40, width: width, height: cardHeight)
        return 40 + cardHeight + 16
    }
}

@MainActor
final class TaskDocumentView: FlippedView {
    private let store: Store
    private var sections: [TaskSectionView] = []

    /// The text field for the currently open "add subtask" row, if any.
    weak var inlineField: NSTextField?

    var onToggle: ((UUID, TaskListKind) -> Void)?
    var onDelete: ((UUID, TaskListKind) -> Void)?
    var onBeginSubtask: ((UUID) -> Void)?
    var onInlineTextChange: ((String) -> Void)?
    var onInlineSubmit: ((UUID, String) -> Void)?
    var onInlineCancel: (() -> Void)?

    init(store: Store) {
        self.store = store
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Rebuilds both category sections from the current store state.
    func reload(inlineParent: UUID?, inlineDraft: String) {
        for section in sections {
            section.removeFromSuperview()
        }
        sections.removeAll()
        inlineField = nil

        for kind in TaskListKind.allCases {
            let section = TaskSectionView(
                kind: kind,
                items: store.state.items(for: kind),
                inlineParent: inlineParent,
                inlineDraft: inlineDraft,
                bodyFontSize: store.bodyTextSize.fontSize
            )

            section.onToggle = { [weak self] id, list in self?.onToggle?(id, list) }
            section.onDelete = { [weak self] id, list in self?.onDelete?(id, list) }
            section.onBeginSubtask = { [weak self] id in self?.onBeginSubtask?(id) }
            section.onInlineTextChange = { [weak self] text in self?.onInlineTextChange?(text) }
            section.onInlineSubmit = { [weak self] id, text in self?.onInlineSubmit?(id, text) }
            section.onInlineCancel = { [weak self] in self?.onInlineCancel?() }

            addSubview(section)
            sections.append(section)

            if let field = section.inlineField {
                inlineField = field
            }
        }
    }

    /// Lays out sections for the given document width and returns the content height.
    func layoutContent(width: CGFloat) -> CGFloat {
        let inset: CGFloat = 16
        // Each task row (and its section header) is 15% narrower than before,
        // centered so both sides keep the same breathing room.
        let sectionWidth = max(0, (width - inset * 2) * 0.85)
        let sectionX = (width - sectionWidth) / 2
        var y: CGFloat = 5
        for section in sections {
            let height = section.layoutSection(width: sectionWidth)
            section.frame = NSRect(x: sectionX, y: y, width: sectionWidth, height: height)
            y += height
        }
        return y + 12
    }

    func yPosition(of kind: TaskListKind) -> CGFloat? {
        sections.first(where: { $0.kind == kind })?.frame.minY
    }

    func applyAppearance() {
        for section in sections {
            section.applyAppearance()
        }
    }
}
