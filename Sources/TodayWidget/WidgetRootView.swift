import AppKit

@MainActor
final class WidgetRootView: FlippedView {
    static let cornerRadius: CGFloat = 34

    private let store: Store

    private let backgroundView = PanelBackgroundView()
    private let headerView: HeaderView
    private let topRule = HairlineView()
    private let scrollView = NSScrollView()
    private let documentView: TaskDocumentView
    private let scrollIndicator = ScrollIndicatorView()
    private let bottomRule = HairlineView()
    private let footerView: FooterView
    private var edgeViews: [EdgeResizeView] = []

    private var inlineParentID: UUID?
    private var inlineDraft = ""

    init(store: Store) {
        self.store = store
        self.headerView = HeaderView(store: store)
        self.documentView = TaskDocumentView(store: store)
        self.footerView = FooterView(store: store)
        super.init(frame: .zero)

        wantsLayer = true
        layer?.cornerRadius = Self.cornerRadius
        layer?.masksToBounds = true
        layer?.backgroundColor = NSColor.clear.cgColor

        addSubview(backgroundView)
        addSubview(headerView)
        addSubview(topRule)

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.verticalScrollElasticity = .allowed
        scrollView.contentView.drawsBackground = false
        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.documentView = documentView
        addSubview(scrollView)
        addSubview(scrollIndicator)

        addSubview(bottomRule)
        addSubview(footerView)

        scrollIndicator.scrollView = scrollView
        scrollIndicator.onScroll = { [weak self] offset in
            self?.scroll(to: offset)
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(clipViewBoundsChanged(_:)),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )

        setupEdgeResizing()

        documentView.onToggle = { [weak self] id, list in
            self?.store.toggle(id: id, in: list)
        }
        documentView.onDelete = { [weak self] id, list in
            self?.deleteItem(id, in: list)
        }
        documentView.onBeginSubtask = { [weak self] id in
            self?.beginSubtask(id)
        }
        documentView.onInlineTextChange = { [weak self] text in
            guard let self else { return }
            self.inlineDraft = text
            self.footerView.externalDraftAvailable = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        documentView.onInlineSubmit = { [weak self] id, text in
            self?.submitInline(parentID: id, text: text)
        }
        documentView.onInlineCancel = { [weak self] in
            self?.cancelInline()
        }

        footerView.onTaskAdded = { [weak self] kind in
            self?.scrollToSection(kind)
        }
        footerView.onExternalSubmit = { [weak self] in
            self?.submitActiveSubtaskIfPossible()
        }

        store.onStateChange = { [weak self] in
            self?.stateDidChange()
        }
        store.onBackgroundChange = { [weak self] in
            self?.applyBackgroundTransparency()
        }

        reloadContent()
        applyBackgroundTransparency()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupEdgeResizing() {
        let edges: [EdgeResizeView.Edge] = [
            .top, .bottom, .left, .right,
            .topLeft, .topRight, .bottomLeft, .bottomRight
        ]
        for edge in edges {
            let view = EdgeResizeView(edge: edge)
            view.onEnd = { [weak self] in
                guard let self, let window = self.window else { return }
                AppDelegate.shared.saveWindowFrame(window.frame)
            }
            addSubview(view)
            edgeViews.append(view)
        }
    }

    // MARK: Layout

    override func layout() {
        super.layout()
        let width = bounds.width
        let height = bounds.height
        guard width > 0, height > 0 else { return }

        backgroundView.frame = bounds

        let headerHeight = HeaderView.height
        headerView.frame = NSRect(x: 0, y: 0, width: width, height: headerHeight)
        topRule.frame = NSRect(x: 0, y: headerHeight, width: width, height: 1)

        let footerHeight = FooterView.height
        footerView.frame = NSRect(x: 0, y: height - footerHeight, width: width, height: footerHeight)
        bottomRule.frame = NSRect(x: 0, y: height - footerHeight - 1, width: width, height: 1)

        let scrollTop = headerHeight + 1
        let scrollHeight = max(0, height - scrollTop - footerHeight - 1)
        scrollView.frame = NSRect(x: 0, y: scrollTop, width: width, height: scrollHeight)
        scrollIndicator.frame = NSRect(
            x: width - 15,
            y: scrollTop + 5,
            width: 8,
            height: max(0, scrollHeight - 10)
        )

        guard scrollHeight > 0 else { return }
        let clipSize = scrollView.contentSize
        guard clipSize.width > 0 else { return }

        let contentHeight = documentView.layoutContent(width: clipSize.width)
        documentView.frame = NSRect(
            x: 0,
            y: 0,
            width: clipSize.width,
            height: max(contentHeight, clipSize.height)
        )
        updateScrollIndicator()

        layoutEdgeViews(width: width, height: height)
    }

    private func layoutEdgeViews(width: CGFloat, height: CGFloat) {
        guard !edgeViews.isEmpty else { return }
        let thickness: CGFloat = 7
        let corner: CGFloat = 13
        for view in edgeViews {
            switch view.edge {
            case .top:
                view.frame = NSRect(x: corner, y: 0, width: max(0, width - corner * 2), height: thickness)
            case .bottom:
                view.frame = NSRect(x: corner, y: max(0, height - thickness), width: max(0, width - corner * 2), height: thickness)
            case .left:
                view.frame = NSRect(x: 0, y: corner, width: thickness, height: max(0, height - corner * 2))
            case .right:
                view.frame = NSRect(x: max(0, width - thickness), y: corner, width: thickness, height: max(0, height - corner * 2))
            case .topLeft:
                view.frame = NSRect(x: 0, y: 0, width: corner, height: corner)
            case .topRight:
                view.frame = NSRect(x: max(0, width - corner), y: 0, width: corner, height: corner)
            case .bottomLeft:
                view.frame = NSRect(x: 0, y: max(0, height - corner), width: corner, height: corner)
            case .bottomRight:
                view.frame = NSRect(x: max(0, width - corner), y: max(0, height - corner), width: corner, height: corner)
            }
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        headerView.applyAppearance()
        footerView.applyAppearance()
        documentView.applyAppearance()
        backgroundView.overlay.needsDisplay = true
        topRule.needsDisplay = true
        bottomRule.needsDisplay = true
        scrollIndicator.needsDisplay = true
    }

    // MARK: Reloading

    private func reloadContent() {
        headerView.refresh()
        documentView.reload(inlineParent: inlineParentID, inlineDraft: inlineDraft)
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    private func stateDidChange() {
        headerView.refresh()
        documentView.reload(inlineParent: inlineParentID, inlineDraft: inlineDraft)
        footerView.applyAppearance()
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    func refreshPinState() {
        headerView.refreshPin()
    }

    private func applyBackgroundTransparency() {
        let transparency = min(max(store.backgroundTransparency, 0), 1)
        backgroundView.alphaValue = CGFloat(1 - transparency)
    }

    // MARK: Inline subtasks

    private func beginSubtask(_ parentID: UUID) {
        inlineParentID = parentID
        inlineDraft = ""
        footerView.externalDraftAvailable = false
        reloadContent()
        refocusInline(scroll: true)
    }

    private func submitInline(parentID: UUID, text: String) {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            cancelInline()
            return
        }
        guard let kind = kind(containing: parentID) else { return }

        // Each subtask is a single entry: after adding it, close this inline
        // row. Adding another subtask starts again from the parent's "…" menu.
        inlineParentID = nil
        inlineDraft = ""
        footerView.externalDraftAvailable = false
        _ = store.addSubtask(title, to: parentID, in: kind)
        window?.makeFirstResponder(nil)
    }

    /// The main green plus button submits an in-progress subtask when the
    /// regular task field is empty. This keeps adding subtasks to one parent
    /// going even if the user reaches for the big plus button.
    private func submitActiveSubtaskIfPossible() {
        guard let parentID = inlineParentID else { return }
        let title = inlineDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        submitInline(parentID: parentID, text: title)
    }

    private func cancelInline() {
        inlineParentID = nil
        inlineDraft = ""
        footerView.externalDraftAvailable = false
        reloadContent()
        window?.makeFirstResponder(nil)
    }

    private func refocusInline(scroll: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self, let field = self.documentView.inlineField else { return }
            if let window = self.window, !window.isKeyWindow {
                window.makeKey()
            }
            if field.currentEditor() == nil {
                self.window?.makeFirstResponder(field)
            }
            if scroll {
                self.layoutSubtreeIfNeeded()
                let rect = field.convert(field.bounds, to: self.documentView).insetBy(dx: -4, dy: -28)
                self.documentView.scrollToVisible(rect)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                guard let self, let field = self.documentView.inlineField, self.inlineParentID != nil else { return }
                if field.currentEditor() == nil {
                    self.window?.makeFirstResponder(field)
                }
            }
        }
    }

    private func kind(containing parentID: UUID) -> TaskListKind? {
        for kind in TaskListKind.allCases {
            if store.state.items(for: kind).contains(where: {
                $0.id == parentID || $0.children.contains(where: { $0.id == parentID })
            }) {
                return kind
            }
        }
        return nil
    }

    // MARK: Deletion

    private func deleteItem(_ id: UUID, in list: TaskListKind) {
        if inlineParentID == id {
            inlineParentID = nil
            inlineDraft = ""
            footerView.externalDraftAvailable = false
        }
        store.delete(id: id, in: list)
    }

    // MARK: Scrolling

    private func scrollToSection(_ kind: TaskListKind) {
        layoutSubtreeIfNeeded()
        guard let sectionY = documentView.yPosition(of: kind) else { return }
        let clipView = scrollView.contentView
        let maximumY = max(0, documentView.bounds.height - clipView.bounds.height)
        let targetY = min(max(0, sectionY - 5), maximumY)
        clipView.scroll(to: NSPoint(x: 0, y: targetY))
        scrollView.reflectScrolledClipView(clipView)
        updateScrollIndicator()
    }

    private func scroll(to offset: CGFloat) {
        let clipView = scrollView.contentView
        let maximumY = max(0, documentView.bounds.height - clipView.bounds.height)
        let targetY = min(max(0, offset), maximumY)
        clipView.scroll(to: NSPoint(x: 0, y: targetY))
        scrollView.reflectScrolledClipView(clipView)
        updateScrollIndicator()
    }

    @objc private func clipViewBoundsChanged(_ notification: Notification) {
        updateScrollIndicator()
    }

    private func updateScrollIndicator() {
        scrollIndicator.update(
            contentHeight: documentView.bounds.height,
            pageHeight: scrollView.contentSize.height,
            scrollOffset: scrollView.contentView.bounds.origin.y
        )
    }
}
