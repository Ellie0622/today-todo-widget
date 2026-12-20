import AppKit

/// The little settings panel shown from the gear button in the footer.
/// It contains the only two display preferences: body text size and the
/// extra transparency applied to the glass background.
@MainActor
final class SettingsPopoverViewController: NSViewController {
    private let store: Store
    private let fontControl: NSSegmentedControl
    private let transparencySlider: NSSlider
    private let transparencyValueLabel = NSTextField(labelWithString: "")

    init(store: Store) {
        self.store = store
        let labels = BodyTextSize.menuOrder.map(\.title)
        self.fontControl = NSSegmentedControl(
            labels: labels,
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )
        self.transparencySlider = NSSlider(
            value: store.backgroundTransparency,
            minValue: 0,
            maxValue: 1,
            target: nil,
            action: nil
        )
        super.init(nibName: nil, bundle: nil)
        preferredContentSize = NSSize(width: 284, height: 160)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: 284, height: 160))

        let fontTitle = NSTextField(labelWithString: "正文字号")
        fontTitle.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        fontTitle.textColor = .labelColor
        fontTitle.frame = NSRect(x: 16, y: 14, width: 180, height: 18)

        fontControl.segmentStyle = .rounded
        fontControl.segmentDistribution = .fillEqually
        fontControl.controlSize = .regular
        fontControl.selectedSegment = BodyTextSize.menuOrder.firstIndex(of: store.bodyTextSize) ?? 1
        fontControl.target = self
        fontControl.action = #selector(fontSizeChanged(_:))
        fontControl.frame = NSRect(x: 16, y: 36, width: 252, height: 26)
        fontControl.setAccessibilityLabel("正文字号")

        let transparencyTitle = NSTextField(labelWithString: "背景透明度")
        transparencyTitle.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        transparencyTitle.textColor = .labelColor
        transparencyTitle.frame = NSRect(x: 16, y: 78, width: 160, height: 18)

        transparencyValueLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        transparencyValueLabel.textColor = .secondaryLabelColor
        transparencyValueLabel.alignment = .right
        transparencyValueLabel.frame = NSRect(x: 188, y: 78, width: 80, height: 18)

        transparencySlider.isContinuous = true
        transparencySlider.controlSize = .regular
        transparencySlider.target = self
        transparencySlider.action = #selector(transparencyChanged(_:))
        transparencySlider.frame = NSRect(x: 12, y: 100, width: 260, height: 22)
        transparencySlider.setAccessibilityLabel("背景透明度")

        let hint = NSTextField(labelWithString: "0% 为系统玻璃，100% 完全透出壁纸")
        hint.font = NSFont.systemFont(ofSize: 11, weight: .regular)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 16, y: 128, width: 252, height: 16)

        for view in [fontTitle, fontControl, transparencyTitle, transparencyValueLabel, transparencySlider, hint] {
            root.addSubview(view)
        }

        updateTransparencyLabel()
        self.view = root
    }

    @objc private func fontSizeChanged(_ sender: NSSegmentedControl) {
        let index = sender.selectedSegment
        guard BodyTextSize.menuOrder.indices.contains(index) else { return }
        store.bodyTextSize = BodyTextSize.menuOrder[index]
    }

    @objc private func transparencyChanged(_ sender: NSSlider) {
        store.backgroundTransparency = sender.doubleValue
        updateTransparencyLabel()
    }

    private func updateTransparencyLabel() {
        let value = Int((store.backgroundTransparency * 100).rounded())
        transparencyValueLabel.stringValue = "\(value)%"
    }
}
