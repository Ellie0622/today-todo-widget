import AppKit

final class WidgetWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    static var shared: AppDelegate!

    let store = Store()
    private(set) var window: WidgetWindow!
    private var rootView: WidgetRootView?
    private var statusItem: NSStatusItem!
    private var revealGeneration = 0

    private let loginItemLabel = "com.ailingyawang.todaywidget"
    private let defaultWidgetSize = NSSize(width: 380, height: 600)
    private let minimumWidgetSize = NSSize(width: 360, height: 500)
    private let maximumWidgetSize = NSSize(width: 720, height: 1200)

    private var loginAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(loginItemLabel).plist")
    }

    private var desktopLevel: NSWindow.Level {
        // The system's desktop widgets also live at desktopIconWindow + 2.
        return NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 2)
    }

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.accessory)

        setupMainMenu()
        setupStatusItem()
        createWindow()

        // If the login helper exists, always keep it pointing at the current app location.
        if isLoginItemEnabled {
            writeLoginAgent()
        }

        let defaults = UserDefaults.standard
        let firstLaunch = !defaults.bool(forKey: "today.hasLaunchedOnce")
        defaults.set(true, forKey: "today.hasLaunchedOnce")

        // On the very first run, surface the widget briefly so it is immediately
        // visible, then let it settle onto the desktop like a system widget.
        showWidget(activate: false, temporaryReveal: firstLaunch, revealDuration: 8.0)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let window {
            saveWindowFrame(window.frame)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWidget(activate: true, temporaryReveal: true)
        return false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    // MARK: Window

    private func createWindow() {
        let frame = restoredFrame() ?? defaultFrame()
        let widget = WidgetWindow(
            contentRect: frame,
            styleMask: [.borderless, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        widget.title = "Today"
        widget.titleVisibility = .hidden
        widget.titlebarAppearsTransparent = true
        widget.isOpaque = false
        widget.backgroundColor = .clear
        widget.hasShadow = true
        widget.isMovableByWindowBackground = true
        widget.isReleasedWhenClosed = false
        widget.minSize = minimumWidgetSize
        widget.maxSize = maximumWidgetSize
        widget.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        widget.tabbingMode = .disallowed
        widget.isExcludedFromWindowsMenu = true
        widget.delegate = self
        widget.setFrame(frame, display: false)
        widget.standardWindowButton(.closeButton)?.isHidden = true
        widget.standardWindowButton(.miniaturizeButton)?.isHidden = true
        widget.standardWindowButton(.zoomButton)?.isHidden = true

        let root = WidgetRootView(store: store)
        root.frame = NSRect(origin: .zero, size: frame.size)
        root.autoresizingMask = [.width, .height]
        widget.contentView = root
        rootView = root

        store.onPinChange = { [weak self] in
            guard let self else { return }
            self.revealGeneration += 1
            self.applyWindowLevel()
            self.rootView?.refreshPinState()
        }

        widget.level = store.isPinned ? .floating : desktopLevel

        window = widget
    }

    private func defaultFrame() -> NSRect {
        let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let size = defaultWidgetSize
        let x = visible.midX - size.width / 2
        let y = visible.midY - size.height / 2
        return NSRect(origin: NSPoint(x: x, y: y), size: size)
    }

    private func restoredFrame() -> NSRect? {
        guard let raw = UserDefaults.standard.string(forKey: Store.Keys.windowFrame) else { return nil }
        var frame = NSRectFromString(raw)
        guard frame.width > 20, frame.height > 20 else { return nil }

        // Keep a saved size, but enforce the current minimum so the compact
        // header always stays under 30% of the widget height.
        frame.size.width = min(max(frame.width, minimumWidgetSize.width), maximumWidgetSize.width)
        frame.size.height = min(max(frame.height, minimumWidgetSize.height), maximumWidgetSize.height)

        // Make sure enough of the widget is still on an attached display.
        let isReachable = NSScreen.screens.contains { screen in
            let intersection = screen.visibleFrame.intersection(frame)
            return !intersection.isNull && intersection.width >= 140 && intersection.height >= 140
        }
        guard isReachable else { return nil }

        // Clamp to the display it lives on.
        if let screen = NSScreen.screens.first(where: { $0.visibleFrame.intersects(frame) }) {
            let visible = screen.visibleFrame
            if frame.minX < visible.minX { frame.origin.x = visible.minX }
            if frame.maxX > visible.maxX { frame.origin.x = visible.maxX - frame.width }
            if frame.maxY > visible.maxY { frame.origin.y = visible.maxY - frame.height }
            if frame.minY < visible.minY { frame.origin.y = visible.minY }
        }
        return frame
    }

    func saveWindowFrame(_ frame: NSRect) {
        UserDefaults.standard.set(NSStringFromRect(frame), forKey: Store.Keys.windowFrame)
    }

    func windowDidMove(_ notification: Notification) {
        guard let window, window.isVisible else { return }
        saveWindowFrame(window.frame)
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        guard let window else { return }
        saveWindowFrame(window.frame)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        if NSApp.activationPolicy() == .accessory {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func applyWindowLevel() {
        guard let window else { return }
        window.level = store.isPinned ? .floating : desktopLevel
    }

    // MARK: Showing / hiding

    func showWidget(activate: Bool = true, temporaryReveal: Bool = false, revealDuration: TimeInterval = 3.2) {
        guard let window else { return }
        let shouldReveal = temporaryReveal && !store.isPinned

        if shouldReveal {
            // Temporarily lift a desktop widget so the user can find it after
            // choosing "Show" from the menu bar. It settles back down on its own.
            revealGeneration += 1
            window.level = .floating
        }

        window.orderFrontRegardless()

        if activate {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKey()
        }

        if shouldReveal {
            let generation = revealGeneration
            DispatchQueue.main.asyncAfter(deadline: .now() + revealDuration) { [weak self] in
                guard let self, self.revealGeneration == generation, !self.store.isPinned else { return }
                self.revealGeneration += 1
                self.applyWindowLevel()
            }
        }
    }

    func hideWidget() {
        revealGeneration += 1
        window?.orderOut(nil)
    }

    // MARK: Main menu

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu(title: "Today 待办")

        let show = NSMenuItem(title: "显示 Today 小组件", action: #selector(showWidgetAction(_:)), keyEquivalent: "")
        show.target = self
        appMenu.addItem(show)

        let hide = NSMenuItem(title: "隐藏到菜单栏", action: #selector(hideWidgetAction(_:)), keyEquivalent: "w")
        hide.target = self
        appMenu.addItem(hide)
        appMenu.addItem(.separator())

        let quit = NSMenuItem(title: "退出 Today 待办", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        appMenu.addItem(quit)

        appMenuItem.submenu = appMenu
        NSApp.mainMenu = mainMenu
    }

    // MARK: Status item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let configuration = NSImage.SymbolConfiguration(pointSize: 14.5, weight: .medium)
            let image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "Today")?
                .withSymbolConfiguration(configuration)
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Today 待办"
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        menu.addItem(menuItem("显示 Today 小组件", #selector(showWidgetAction(_:))))
        menu.addItem(menuItem("隐藏到菜单栏", #selector(hideWidgetAction(_:))))
        menu.addItem(.separator())

        let pin = menuItem("置顶显示", #selector(togglePinAction(_:)))
        pin.state = store.isPinned ? .on : .off
        menu.addItem(pin)

        let sizeItem = NSMenuItem(title: "尺寸", action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu()
        sizeMenu.autoenablesItems = false
        sizeMenu.addItem(menuItem("小 · 360 × 500", #selector(sizeSmallAction(_:))))
        sizeMenu.addItem(menuItem("中 · 380 × 600", #selector(sizeMediumAction(_:))))
        sizeMenu.addItem(menuItem("大 · 440 × 740", #selector(sizeLargeAction(_:))))
        sizeMenu.addItem(.separator())
        sizeMenu.addItem(menuItem("恢复默认位置和大小", #selector(resetFrameAction(_:))))
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        menu.addItem(menuItem("打开数据文件夹", #selector(openDataFolderAction(_:))))
        menu.addItem(.separator())

        let login = menuItem("开机自动启动", #selector(toggleLoginItemAction(_:)))
        login.state = isLoginItemEnabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        menu.addItem(menuItem("退出 Today 待办", #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func menuItem(_ title: String, _ action: Selector, keyEquivalent: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = selectedTarget(for: action)
        return item
    }

    private func selectedTarget(for action: Selector) -> AnyObject? {
        action == #selector(NSApplication.terminate(_:)) ? NSApp : self
    }

    // MARK: Menu actions

    @objc private func showWidgetAction(_ sender: Any?) {
        showWidget(activate: true, temporaryReveal: true)
    }

    @objc private func hideWidgetAction(_ sender: Any?) {
        hideWidget()
    }

    @objc private func togglePinAction(_ sender: Any?) {
        store.isPinned.toggle()
    }

    @objc private func sizeSmallAction(_ sender: Any?) {
        setWidgetSize(NSSize(width: 360, height: 500))
    }

    @objc private func sizeMediumAction(_ sender: Any?) {
        setWidgetSize(NSSize(width: 380, height: 600))
    }

    @objc private func sizeLargeAction(_ sender: Any?) {
        setWidgetSize(NSSize(width: 440, height: 740))
    }

    @objc private func resetFrameAction(_ sender: Any?) {
        guard let window else { return }
        let frame = defaultFrame()
        window.setFrame(frame, display: true, animate: true)
        saveWindowFrame(frame)
        showWidget(activate: true, temporaryReveal: false)
    }

    private func setWidgetSize(_ size: NSSize) {
        guard let window else { return }
        let clamped = NSSize(
            width: min(max(size.width, window.minSize.width), window.maxSize.width),
            height: min(max(size.height, window.minSize.height), window.maxSize.height)
        )
        let old = window.frame
        var frame = NSRect(
            x: old.midX - clamped.width / 2,
            y: old.maxY - clamped.height,
            width: clamped.width,
            height: clamped.height
        )
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            frame.origin.x = min(max(visible.minX + 8, frame.origin.x), max(visible.minX + 8, visible.maxX - clamped.width - 8))
            frame.origin.y = min(max(visible.minY + 8, frame.origin.y), max(visible.minY + 8, visible.maxY - clamped.height - 8))
        }
        window.setFrame(frame, display: true, animate: true)
        saveWindowFrame(frame)
    }

    @objc private func openDataFolderAction(_ sender: Any?) {
        NSWorkspace.shared.activateFileViewerSelecting([store.dataFileURL])
    }

    // MARK: Login item

    private var isLoginItemEnabled: Bool {
        FileManager.default.fileExists(atPath: loginAgentURL.path)
    }

    @objc private func toggleLoginItemAction(_ sender: Any?) {
        if isLoginItemEnabled {
            try? FileManager.default.removeItem(at: loginAgentURL)
        } else {
            writeLoginAgent()
        }
    }

    private func writeLoginAgent() {
        let directory = loginAgentURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let plist: [String: Any] = [
            "Label": loginItemLabel,
            "ProgramArguments": ["/usr/bin/open", "-g", "-a", Bundle.main.bundlePath],
            "RunAtLoad": true,
            "LimitLoadToSessionType": "Aqua"
        ]
        guard let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) else {
            return
        }
        try? data.write(to: loginAgentURL, options: .atomic)
    }
}
