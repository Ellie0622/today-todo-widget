import Foundation

enum TaskListKind: String, Codable, CaseIterable, Identifiable {
    case work
    case life

    var id: String { rawValue }

    var title: String {
        switch self {
        case .work: return "Work"
        case .life: return "Life"
        }
    }

    var symbolName: String {
        switch self {
        case .work: return "book"
        case .life: return "leaf"
        }
    }
}

enum BodyTextSize: Int, CaseIterable {
    case small = 0
    case standard = 1
    case large = 2
    case extraLarge = 3

    /// Display order for menus.
    static let menuOrder: [BodyTextSize] = [.small, .standard, .large, .extraLarge]

    var title: String {
        switch self {
        case .small: return "小"
        case .standard: return "标准"
        case .large: return "大"
        case .extraLarge: return "特大"
        }
    }

    var fontSize: CGFloat {
        switch self {
        case .small: return 16
        case .standard: return 18
        case .large: return 21
        case .extraLarge: return 24
        }
    }
}

struct TodoItem: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var isDone: Bool
    var children: [TodoItem]

    init(id: UUID = UUID(), title: String, isDone: Bool = false, children: [TodoItem] = []) {
        self.id = id
        self.title = title
        self.isDone = isDone
        self.children = children
    }
}

struct AppState: Codable, Equatable {
    var work: [TodoItem]
    var life: [TodoItem]

    /// The initial content mirrors the reference widget: 5 of 8 done (63%),
    /// and every Life item is complete.
    static let seed = AppState(
        work: [
            TodoItem(title: "德语论文提交", isDone: false),
            TodoItem(title: "paperwriting", isDone: true),
            TodoItem(title: "duolingo", isDone: true),
            TodoItem(title: "legal English notes", isDone: true),
            TodoItem(title: "review slides", isDone: false),
            TodoItem(title: "email advisor", isDone: false)
        ],
        life: [
            TodoItem(title: "do exercise", isDone: true),
            TodoItem(title: "plan tomorrow", isDone: true)
        ]
    )

    func items(for list: TaskListKind) -> [TodoItem] {
        switch list {
        case .work: return work
        case .life: return life
        }
    }
}

@MainActor
final class Store {
    var state: AppState {
        didSet {
            save()
            onStateChange?()
        }
    }

    var selectedList: TaskListKind {
        didSet {
            guard oldValue != selectedList else { return }
            UserDefaults.standard.set(selectedList.rawValue, forKey: Keys.selectedList)
        }
    }

    /// true = the widget floats above normal windows; false = it lives on the desktop.
    var isPinned: Bool {
        didSet {
            guard oldValue != isPinned else { return }
            UserDefaults.standard.set(isPinned, forKey: Keys.pinned)
            onPinChange?()
        }
    }

    /// Only the body text (task titles and task entry fields) follows this setting.
    /// The header keeps its own fixed typography.
    var bodyTextSize: BodyTextSize {
        didSet {
            guard oldValue != bodyTextSize else { return }
            UserDefaults.standard.set(bodyTextSize.rawValue, forKey: Keys.bodyTextSize)
            onStateChange?()
        }
    }

    /// Extra transparency applied on top of the system glass: 0 = standard
    /// glass, 1 = the panel background is fully transparent.
    var backgroundTransparency: Double {
        didSet {
            let clamped = min(max(backgroundTransparency, 0), 1)
            if clamped != backgroundTransparency {
                backgroundTransparency = clamped
                return
            }
            guard oldValue != backgroundTransparency else { return }
            UserDefaults.standard.set(backgroundTransparency, forKey: Keys.backgroundTransparency)
            onBackgroundChange?()
        }
    }

    /// Called after `state` has been replaced, so the UI always reads fresh values.
    var onStateChange: (() -> Void)?
    /// Called after `isPinned` has changed.
    var onPinChange: (() -> Void)?
    /// Called after the background transparency has changed.
    var onBackgroundChange: (() -> Void)?

    enum Keys {
        static let selectedList = "today.selectedList"
        static let pinned = "today.isPinned"
        static let windowFrame = "today.windowFrame"
        static let bodyTextSize = "today.bodyTextSize"
        static let backgroundTransparency = "today.backgroundTransparency"
    }

    private let dataURL: URL

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("TodayWidget", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        dataURL = directory.appendingPathComponent("data.json")

        if let data = try? Data(contentsOf: dataURL),
           let decoded = try? JSONDecoder().decode(AppState.self, from: data) {
            state = decoded
        } else {
            state = .seed
        }
        selectedList = TaskListKind(rawValue: UserDefaults.standard.string(forKey: Keys.selectedList) ?? "") ?? .work
        isPinned = UserDefaults.standard.bool(forKey: Keys.pinned)
        if let raw = UserDefaults.standard.object(forKey: Keys.bodyTextSize) as? Int,
           let saved = BodyTextSize(rawValue: raw) {
            bodyTextSize = saved
        } else {
            bodyTextSize = .standard
        }
        backgroundTransparency = min(
            max(UserDefaults.standard.double(forKey: Keys.backgroundTransparency), 0),
            1
        )

        // Bring older data in line with the "parent = sum of its children" rule.
        syncDerivedCompletion()

        // Ensure a data file exists on first launch.
        save()
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: dataURL, options: .atomic)
    }

    // MARK: Derived values

    private func flattened(_ items: [TodoItem]) -> [TodoItem] {
        items.flatMap { [$0] + flattened($0.children) }
    }

    /// A parent with children is a group, not a task of its own: only the
    /// childless items count toward totals and progress.
    private func leafCounts(_ items: [TodoItem]) -> (done: Int, total: Int) {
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

    var allItems: [TodoItem] {
        flattened(state.work) + flattened(state.life)
    }

    var overallCounts: (done: Int, total: Int) {
        let work = leafCounts(state.work)
        let life = leafCounts(state.life)
        return (work.done + life.done, work.total + life.total)
    }

    var progress: Double {
        let counts = overallCounts
        guard counts.total > 0 else { return 0 }
        return Double(counts.done) / Double(counts.total)
    }

    var progressPercent: Int {
        Int((progress * 100).rounded())
    }

    func counts(for list: TaskListKind) -> (done: Int, total: Int) {
        leafCounts(state.items(for: list))
    }

    // MARK: Mutations

    private func updateItem(id: UUID, in list: TaskListKind, transform: (inout TodoItem) -> Void) -> Bool {
        switch list {
        case .work:
            return update(&state.work, id: id, transform: transform)
        case .life:
            return update(&state.life, id: id, transform: transform)
        }
    }

    private func update(_ items: inout [TodoItem], id: UUID, transform: (inout TodoItem) -> Void) -> Bool {
        for index in items.indices {
            if items[index].id == id {
                transform(&items[index])
                return true
            }
            if update(&items[index].children, id: id, transform: transform) {
                return true
            }
        }
        return false
    }

    private func cascade(_ children: inout [TodoItem], done: Bool) {
        for index in children.indices {
            children[index].isDone = done
            cascade(&children[index].children, done: done)
        }
    }

    /// A parent is complete exactly when all of its children are complete.
    private func syncDerivedCompletion(_ items: inout [TodoItem]) {
        for index in items.indices {
            if items[index].children.isEmpty { continue }
            syncDerivedCompletion(&items[index].children)
            items[index].isDone = items[index].children.allSatisfy(\.isDone)
        }
    }

    private func syncDerivedCompletion() {
        syncDerivedCompletion(&state.work)
        syncDerivedCompletion(&state.life)
    }

    /// Checking a parent completes all of its descendants, and checking the
    /// last open child completes the parent. Unchecking a child reopens the
    /// parent; unchecking a parent clears every descendant.
    func toggle(id: UUID, in list: TaskListKind) {
        _ = updateItem(id: id, in: list) { item in
            let next = !item.isDone
            item.isDone = next
            cascade(&item.children, done: next)
        }
        syncDerivedCompletion()
    }

    @discardableResult
    func addTask(_ rawTitle: String, to list: TaskListKind) -> Bool {
        let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        let item = TodoItem(title: title, isDone: false)
        switch list {
        case .work: state.work.insert(item, at: 0)
        case .life: state.life.insert(item, at: 0)
        }
        return true
    }

    @discardableResult
    func addSubtask(_ rawTitle: String, to parentID: UUID, in list: TaskListKind) -> Bool {
        let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        var didAdd = false
        _ = updateItem(id: parentID, in: list) { parent in
            parent.children.append(TodoItem(title: title, isDone: false))
            // Adding an open child always makes the group incomplete.
            parent.isDone = false
            didAdd = true
        }
        syncDerivedCompletion()
        return didAdd
    }

    func delete(id: UUID, in list: TaskListKind) {
        switch list {
        case .work:
            _ = remove(id: id, from: &state.work)
        case .life:
            _ = remove(id: id, from: &state.life)
        }
        syncDerivedCompletion()
    }

    private func remove(id: UUID, from items: inout [TodoItem]) -> Bool {
        if let index = items.firstIndex(where: { $0.id == id }) {
            items.remove(at: index)
            return true
        }
        for index in items.indices {
            if remove(id: id, from: &items[index].children) {
                return true
            }
        }
        return false
    }

    func clearCompleted() {
        func prune(_ items: [TodoItem]) -> [TodoItem] {
            items.compactMap { item in
                if item.isDone { return nil }
                var copy = item
                copy.children = prune(item.children)
                return copy
            }
        }
        state.work = prune(state.work)
        state.life = prune(state.life)
        syncDerivedCompletion()
    }

    var dataFileURL: URL { dataURL }
}
