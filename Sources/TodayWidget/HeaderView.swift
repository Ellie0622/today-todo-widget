import AppKit

@MainActor
final class HeaderView: FlippedView {
    static let height: CGFloat = 142

    private let store: Store

    private let dateTitleLabel = Make.label(font: Fonts.system(38, .bold))
    private let pinButton = CircleIconButton(symbolName: "pin", tooltip: "置顶显示")
    private let closeButton = CircleIconButton(
        symbolName: "xmark",
        active: true,
        tooltip: "退出 Today 待办",
        activeFillColor: Palette.closeRed
    )
    private let progressBar = ProgressBarView()
    private let countLabel = Make.label(font: Fonts.system(27, .semibold))
    private let percentLabel = Make.label(font: Fonts.rounded(26, .bold), color: Palette.accentText, alignment: .right)
    private let dragOverlay = HeaderDragView()

    private var dateTimer: Timer?

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, MMM d"
        return formatter
    }()

    init(store: Store) {
        self.store = store
        super.init(frame: .zero)

        pinButton.target = self
        pinButton.action = #selector(togglePin)
        closeButton.target = self
        closeButton.action = #selector(quitApp)

        dateTitleLabel.font = Fonts.system(38, .bold)
        dateTitleLabel.maximumNumberOfLines = 1
        dateTitleLabel.cell?.usesSingleLineMode = true
        dateTitleLabel.cell?.lineBreakMode = .byClipping

        percentLabel.textColor = Palette.accentText
        percentLabel.font = Fonts.rounded(26, .bold)
        countLabel.font = Fonts.system(27, .semibold)

        let views: [NSView] = [dateTitleLabel, pinButton, closeButton, progressBar, countLabel, percentLabel, dragOverlay]
        for view in views {
            addSubview(view)
        }

        updateDate()
        refresh()
        applyAppearance()

        dateTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateDate()
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        dateTimer?.invalidate()
    }

    // MARK: Refresh

    func refresh() {
        let counts = store.overallCounts
        updateCountLabel(counts)
        percentLabel.stringValue = "\(store.progressPercent)%"
        progressBar.progress = store.progress
        refreshPin()
        needsLayout = true
    }

    func refreshPin() {
        pinButton.isActive = store.isPinned
        pinButton.symbolName = store.isPinned ? "pin.fill" : "pin"
        let tip = store.isPinned ? "取消置顶（放回桌面）" : "置顶显示（浮在其他窗口上方）"
        pinButton.toolTip = tip
        pinButton.setAccessibilityLabel(tip)
    }

    func applyAppearance() {
        dateTitleLabel.attributedStringValue = Make.attributed(
            Self.dayFormatter.string(from: Date()).uppercased(),
            font: Fonts.system(38, .bold),
            color: Palette.primaryText,
            kern: 0.35,
            lineBreakMode: .byClipping
        )

        progressBar.needsDisplay = true
        pinButton.applyAppearance()
        closeButton.applyAppearance()
        needsLayout = true
    }

    private func updateDate() {
        dateTitleLabel.attributedStringValue = Make.attributed(
            Self.dayFormatter.string(from: Date()).uppercased(),
            font: Fonts.system(38, .bold),
            color: Palette.primaryText,
            kern: 0.35,
            lineBreakMode: .byClipping
        )
    }

    private func updateCountLabel(_ counts: (done: Int, total: Int)) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail

        let text = NSMutableAttributedString(
            string: "\(counts.done) / \(counts.total)",
            attributes: [
                .font: Fonts.system(27, .semibold),
                .foregroundColor: Palette.primaryText,
                .paragraphStyle: paragraph
            ]
        )
        text.append(NSAttributedString(
            string: " completed",
            attributes: [
                .font: Fonts.system(13.5, .medium),
                .foregroundColor: Palette.secondaryText,
                .paragraphStyle: paragraph
            ]
        ))
        countLabel.attributedStringValue = text
    }

    // MARK: Layout

    override func layout() {
        super.layout()
        let width = bounds.width
        let right = width - 22

        closeButton.frame = NSRect(x: right - 24, y: 20, width: 24, height: 24)
        pinButton.frame = NSRect(x: closeButton.frame.minX - 6 - 24, y: 20, width: 24, height: 24)

        let titleWidth = max(80, pinButton.frame.minX - 8 - 22)
        dateTitleLabel.frame = NSRect(x: 22, y: 8, width: titleWidth, height: 48)

        progressBar.frame = NSRect(x: 22, y: 70, width: max(0, width - 44), height: 9)
        countLabel.frame = NSRect(x: 22, y: 85, width: max(80, width - 44 - 110 - 12), height: 40)
        percentLabel.frame = NSRect(x: right - 110, y: 87, width: 110, height: 36)

        dragOverlay.frame = NSRect(x: 0, y: 0, width: max(0, pinButton.frame.minX - 2), height: 60)
    }

    // MARK: Actions

    @objc private func togglePin() {
        store.isPinned.toggle()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
