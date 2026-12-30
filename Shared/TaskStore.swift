import Darwin
import Foundation
import Synchronization

enum TaskPriority: Int, Codable, CaseIterable, Identifiable, Comparable, Sendable {
    case p0 = 0
    case p1 = 1
    case p2 = 2

    var id: Self { self }
    var label: String { "P\(rawValue)" }
    var title: String {
        switch self {
        case .p0: "P0 紧急"
        case .p1: "P1 重要"
        case .p2: "P2 普通"
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

enum PriorityDisplayStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case inline
    case edgeTag
    case cardTint

    var id: Self { self }

    var title: String {
        switch self {
        case .inline: "标题旁"
        case .edgeTag: "伸出标签"
        case .cardTint: "卡片着色"
        }
    }
}

struct Todo: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var title: String
    var isDone: Bool
    var completedAt: Date?
    var reminderAt: Date?
    var scheduledDay: Date?
    var note: String?
    var priority: TaskPriority?

    var scheduledDate: Date? { reminderAt ?? scheduledDay }

    init(_ title: String, id: UUID = UUID(), isDone: Bool = false) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }

    mutating func setDone(_ done: Bool, at date: Date = .now) {
        guard isDone != done else { return }
        isDone = done
        completedAt = done ? date : nil
    }

    @discardableResult
    mutating func move(to day: Date?, calendar: Calendar) -> Bool {
        guard let day else {
            scheduledDay = nil
            reminderAt = nil
            return true
        }
        if let scheduledDate, calendar.isDate(scheduledDate, inSameDayAs: day) { return true }
        guard let reminderAt else {
            scheduledDay = calendar.startOfDay(for: day)
            return true
        }

        let clock = calendar.dateComponents([.hour, .minute, .second], from: reminderAt)
        guard let hour = clock.hour, let minute = clock.minute, let second = clock.second,
              let moved = calendar.date(bySettingHour: hour, minute: minute, second: second,
                                        of: day, matchingPolicy: .strict),
              calendar.isDate(moved, inSameDayAs: day) else { return false }
        self.reminderAt = moved
        scheduledDay = nil
        return true
    }

    func staysOnHome(for days: Int, at date: Date) -> Bool {
        guard isDone, days > 0, let completedAt else { return true }
        return date.timeIntervalSince(completedAt) < Double(days) * 86_400
    }
}

enum GlassList {
    static let group = Bundle.main.object(forInfoDictionaryKey: "GlassListAppGroup") as? String ?? "group.com.tian.glasslist"
    static let bundleID = "com.tian.glasslist"
    static let widgetKind = "com.tian.glasslist.widget.tasks"
    static let openURL = URL(string: "glasslist://open")!
    static let newTaskURL = URL(string: "glasslist://new")!
}

enum TaskDateText {
    private static let zhCN = Locale(identifier: "zh_CN")

    static func reminder(_ date: Date, relativeTo now: Date = .now, calendar: Calendar = .current) -> String {
        var style = Date.FormatStyle.dateTime
            .month().day()
            .hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
            .locale(zhCN)
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        if !calendar.isDate(date, equalTo: now, toGranularity: .year) {
            style = style.year()
        }
        return date.formatted(style)
    }

    static func day(_ date: Date, relativeTo now: Date = .now, calendar: Calendar = .current) -> String {
        var style = Date.FormatStyle.dateTime
            .month().day()
            .locale(zhCN)
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        if !calendar.isDate(date, equalTo: now, toGranularity: .year) {
            style = style.year()
        }
        return date.formatted(style)
    }
}

struct TaskDisplaySettings: Codable, Equatable, Sendable {
    var showsCountdown = true
    var priorityStyle: PriorityDisplayStyle = .inline

    init(showsCountdown: Bool = true, priorityStyle: PriorityDisplayStyle = .inline) {
        self.showsCountdown = showsCountdown
        self.priorityStyle = priorityStyle
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        showsCountdown = try container.decodeIfPresent(Bool.self, forKey: .showsCountdown) ?? true
        priorityStyle = try container.decodeIfPresent(PriorityDisplayStyle.self, forKey: .priorityStyle) ?? .inline
    }
}

/// Decodes each element on its own so one damaged entry doesn't hide the whole list.
private struct LossyTodo: Decodable {
    let value: Todo?

    init(from decoder: Decoder) {
        value = try? Todo(from: decoder)
    }
}

struct TaskStore: Sendable {
    let directory: URL

    private static let cache = Mutex<TaskStore?>(nil)

    static func shared() throws -> TaskStore {
        if let store = cache.withLock({ $0 }),
           FileManager.default.fileExists(atPath: store.directory.path) {
            return store
        }
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: GlassList.group
        ) else {
            throw CocoaError(.fileNoSuchFile)
        }

        let directory = container.appending(path: "Tasks", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = TaskStore(directory: directory)
        cache.withLock { $0 = store }
        return store
    }

    private var file: URL {
        directory.appending(path: "list.json")
    }

    private var colorsFile: URL {
        directory.appending(path: "detail-colors.json")
    }

    private var displaySettingsFile: URL {
        directory.appending(path: "display-settings.json")
    }

    private var themeFile: URL {
        directory.appending(path: "theme.json")
    }

    func load() throws -> [Todo] {
        try loadTasks().tasks
    }

    /// `recovered` is true when the list file was damaged and only part of it (or nothing) could be read.
    /// Call `update { _ in }` to back up the damaged file and write a clean copy.
    func loadTasks() throws -> (tasks: [Todo], recovered: Bool) {
        let result = try read(file, default: [], recover: Self.salvageTasks)
        return (result.value, result.recovered)
    }

    func loadDetailColors() throws -> DetailColors {
        try read(colorsFile, default: DetailColors(), recover: { _ in DetailColors() }).value
    }

    func loadDisplaySettings() throws -> TaskDisplaySettings {
        try read(displaySettingsFile, default: TaskDisplaySettings(), recover: { _ in TaskDisplaySettings() }).value
    }

    func loadTheme() throws -> AppTheme {
        try read(themeFile, default: AppTheme(), recover: { _ in AppTheme() }).value
    }

    private static func salvageTasks(_ data: Data) -> [Todo] {
        ((try? JSONDecoder().decode([LossyTodo].self, from: data)) ?? []).compactMap(\.value)
    }

    private func read<Value: Decodable>(
        _ file: URL, default defaultValue: Value, recover: (Data) -> Value
    ) throws -> (value: Value, recovered: Bool) {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return (defaultValue, false)
        }
        do {
            return (try JSONDecoder().decode(Value.self, from: data), false)
        } catch {
            return (recover(data), true)
        }
    }

    @discardableResult
    func update(_ edit: (inout [Todo]) -> Void) throws -> [Todo] {
        try update(file, lock: "list.lock", default: [], recover: Self.salvageTasks, edit)
    }

    @discardableResult
    func updateDetailColors(_ edit: (inout DetailColors) -> Void) throws -> DetailColors {
        try update(colorsFile, lock: "detail-colors.lock", default: DetailColors(), recover: { _ in DetailColors() }, edit)
    }

    func updateDisplaySettings(_ edit: (inout TaskDisplaySettings) -> Void) throws -> TaskDisplaySettings {
        try update(displaySettingsFile, lock: "display-settings.lock", default: TaskDisplaySettings(),
                   recover: { _ in TaskDisplaySettings() }, edit)
    }

    @discardableResult
    func updateTheme(_ edit: (inout AppTheme) -> Void) throws -> AppTheme {
        try update(themeFile, lock: "theme.lock", default: AppTheme(), recover: { _ in AppTheme() }, edit)
    }

    // Lock a separate file so atomic replacements never replace the lock itself.
    private func update<Value: Codable & Equatable>(
        _ file: URL,
        lock lockName: String,
        default defaultValue: Value,
        recover: (Data) -> Value,
        _ edit: (inout Value) -> Void
    ) throws -> Value {
        let lock = directory.appending(path: lockName)
        let fd = try checkedPOSIX { Darwin.open(lock.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600) }
        defer { close(fd) }
        _ = try checkedPOSIX { flock(fd, LOCK_EX) }

        var (value, recovered) = try read(file, default: defaultValue, recover: recover)
        let previous = value
        edit(&value)
        if recovered {
            try backUpDamagedFile(file)
        }
        if recovered || value != previous {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(value).write(to: file, options: .atomic)
        }
        return value
    }

    /// Keeps the unreadable original next to the list, e.g. `list.damaged-20261124-172900.json`.
    private func backUpDamagedFile(_ file: URL) throws {
        let stamp = Date.now.formatted(.verbatim(
            "\(year: .defaultDigits)\(month: .twoDigits)\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: Calendar(identifier: .gregorian)
        ))
        let name = file.deletingPathExtension().lastPathComponent
        let backup = directory.appending(path: "\(name).damaged-\(stamp).json")
        if !FileManager.default.fileExists(atPath: backup.path) {
            try FileManager.default.copyItem(at: file, to: backup)
        }
    }

    private func checkedPOSIX(_ call: () -> Int32) throws -> Int32 {
        while true {
            let result = call()
            if result >= 0 { return result }
            let error = errno
            if error != EINTR {
                throw POSIXError(POSIXErrorCode(rawValue: error) ?? .EIO)
            }
        }
    }
}
