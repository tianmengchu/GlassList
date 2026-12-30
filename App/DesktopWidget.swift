import AppKit
import Observation
import SwiftUI

private extension DisplayMode {
    var next: DisplayMode {
        switch self {
        case .system: .day
        case .day: .night
        case .night: .system
        }
    }
}

private struct StoredFrame: Codable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    init(_ rect: NSRect) {
        x = rect.origin.x
        y = rect.origin.y
        width = rect.size.width
        height = rect.size.height
    }

    var rect: NSRect {
        NSRect(x: x, y: y, width: width, height: height)
    }
}

@Observable
@MainActor
final class DesktopWidgetController: NSObject, NSWindowDelegate {
    static let visibleKey = "desktopWidgetVisible"
    static let lockedKey = "desktopWidgetLocked"
    static let opacityKey = "desktopWidgetOpacity"
    static let appearanceKey = "desktopWidgetAppearance"
    static let frameKey = "desktopWidgetFrame"

    static let minSize = NSSize(width: 300, height: 320)
    static let maxSize = NSSize(width: 760, height: 1000)
    static let defaultSize = NSSize(width: 400, height: 540)
    static let defaultOpacity = 0.58
    static let opacityRange: ClosedRange<Double> = 0.0...1.0

    private(set) var isVisible: Bool
    private(set) var isLocked: Bool
    private(set) var opacity: Double
    private(set) var appearance: DisplayMode

    @ObservationIgnored private var panel: DesktopWidgetPanel?
    @ObservationIgnored private weak var model: TaskListModel?
    @ObservationIgnored private weak var settings: ReminderShortcutSettings?
    @ObservationIgnored private weak var windowDock: WindowDock?
    @ObservationIgnored private var configured = false

    override init() {
        let defaults = UserDefaults.standard
        isVisible = defaults.bool(forKey: Self.visibleKey)
        isLocked = defaults.bool(forKey: Self.lockedKey)
        if defaults.object(forKey: Self.opacityKey) != nil {
            let stored = defaults.double(forKey: Self.opacityKey)
            opacity = min(Self.opacityRange.upperBound, max(Self.opacityRange.lowerBound, stored))
        } else {
            opacity = Self.defaultOpacity
        }
        appearance = defaults.string(forKey: Self.appearanceKey).flatMap { DisplayMode(rawValue: $0) } ?? .system
        super.init()
    }

    func configure(model: TaskListModel, settings: ReminderShortcutSettings, windowDock: WindowDock) {
        self.model = model
        self.settings = settings
        self.windowDock = windowDock
        guard !configured else {
            if isVisible && panel == nil { show() }
            return
        }
        configured = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        if isVisible {
            model.reload()
            show()
        }
    }

    func setVisible(_ visible: Bool) {
        guard isVisible != visible else {
            if visible && panel?.isVisible != true { show() }
            return
        }
        isVisible = visible
        UserDefaults.standard.set(visible, forKey: Self.visibleKey)
        if visible {
            model?.reload()
            show()
        } else {
            hide()
        }
    }

    func toggle() {
        setVisible(!isVisible)
    }

    func setLocked(_ locked: Bool) {
        isLocked = locked
        UserDefaults.standard.set(locked, forKey: Self.lockedKey)
        panel?.isMovableByWindowBackground = !locked
    }

    func setOpacity(_ value: Double) {
        let clamped = min(Self.opacityRange.upperBound, max(Self.opacityRange.lowerBound, value))
        opacity = clamped
        UserDefaults.standard.set(clamped, forKey: Self.opacityKey)
    }

    func setAppearance(_ mode: DisplayMode) {
        appearance = mode
        UserDefaults.standard.set(mode.rawValue, forKey: Self.appearanceKey)
    }

    func cycleAppearance() {
        setAppearance(appearance.next)
    }

    func resetPosition() {
        let target = defaultFrame()
        saveFrame(target)
        guard let panel else { return }
        panel.setFrame(target, display: true, animate: true)
        panel.invalidateShadow()
    }

    func openMainWindow() {
        if windowDock?.bringMainWindowForward() == true { return }
        NSWorkspace.shared.open(
            [GlassList.openURL],
            withApplicationAt: Bundle.main.bundleURL,
            configuration: NSWorkspace.OpenConfiguration(),
            completionHandler: nil
        )
    }

    private func show() {
        guard let model, let settings else { return }
        if panel == nil {
            panel = makePanel(model: model, settings: settings)
        }
        guard let panel else { return }
        let frame = clampedFrame(loadFrame() ?? defaultFrame())
        panel.setFrame(frame, display: true)
        panel.isMovableByWindowBackground = !isLocked
        panel.orderFront(nil)
        panel.invalidateShadow()
    }

    private func hide() {
        if let panel {
            saveFrame(panel.frame)
            panel.orderOut(nil)
        }
    }

    private func makePanel(model: TaskListModel, settings: ReminderShortcutSettings) -> DesktopWidgetPanel {
        let initialFrame = clampedFrame(loadFrame() ?? defaultFrame())
        let panel = DesktopWidgetPanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.title = "一个完美的todolist桌面小组件"
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isExcludedFromWindowsMenu = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.minSize = Self.minSize
        panel.maxSize = Self.maxSize
        panel.isMovableByWindowBackground = !isLocked
        panel.delegate = self

        let rootView = DesktopWidgetView(controller: self, model: model, settings: settings)
        panel.contentView = NSHostingView(rootView: rootView)
        return panel
    }

    private func defaultFrame() -> NSRect {
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let area = screen?.visibleFrame else {
            return NSRect(origin: NSPoint(x: 100, y: 200), size: Self.defaultSize)
        }
        let margin: CGFloat = 24
        let size = NSSize(
            width: min(Self.defaultSize.width, max(Self.minSize.width, area.width - margin * 2)),
            height: min(Self.defaultSize.height, max(Self.minSize.height, area.height - margin * 2))
        )
        let origin = NSPoint(
            x: area.maxX - size.width - margin,
            y: area.maxY - size.height - margin
        )
        return NSRect(origin: origin, size: size)
    }

    private func clampedFrame(_ frame: NSRect) -> NSRect {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return frame }
        let targetScreen = screens.first { $0.visibleFrame.intersects(frame) } ?? NSScreen.main ?? screens[0]
        let area = targetScreen.visibleFrame

        let width = min(Self.maxSize.width, max(Self.minSize.width, min(frame.width, area.width)))
        let height = min(Self.maxSize.height, max(Self.minSize.height, min(frame.height, area.height)))
        let x = min(area.maxX - width, max(area.minX, frame.origin.x))
        let y = min(area.maxY - height, max(area.minY, frame.origin.y))
        return NSRect(x: x, y: y, width: width, height: height)
    }

    private func loadFrame() -> NSRect? {
        guard let data = UserDefaults.standard.data(forKey: Self.frameKey),
              let stored = try? JSONDecoder().decode(StoredFrame.self, from: data) else {
            return nil
        }
        let rect = stored.rect
        guard rect.origin.x.isFinite, rect.origin.y.isFinite,
              rect.width.isFinite, rect.height.isFinite,
              rect.width > 0, rect.height > 0 else {
            return nil
        }
        return rect
    }

    private func saveFrame(_ frame: NSRect) {
        guard let data = try? JSONEncoder().encode(StoredFrame(frame)) else { return }
        UserDefaults.standard.set(data, forKey: Self.frameKey)
    }

    @objc private func screenChanged() {
        guard let panel, isVisible else { return }
        let adjusted = clampedFrame(panel.frame)
        if adjusted != panel.frame {
            panel.setFrame(adjusted, display: true)
            saveFrame(adjusted)
            panel.invalidateShadow()
        }
    }

    // MARK: - NSWindowDelegate

    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        if isLocked { return sender.frame.size }
        return NSSize(
            width: min(Self.maxSize.width, max(Self.minSize.width, frameSize.width)),
            height: min(Self.maxSize.height, max(Self.minSize.height, frameSize.height))
        )
    }

    func windowDidMove(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === panel else { return }
        saveFrame(window.frame)
    }

    func windowDidResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === panel else { return }
        saveFrame(window.frame)
        window.invalidateShadow()
    }
}

private final class DesktopWidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private enum DesktopFilter: String, CaseIterable, Identifiable {
    case pending = "待办"
    case completed = "已完成"
    case all = "全部"

    var id: Self { self }

    func contains(_ task: Todo) -> Bool {
        switch self {
        case .pending: !task.isDone
        case .completed: task.isDone
        case .all: true
        }
    }
}

struct DesktopWidgetView: View {
    private enum Editor {
        case new
        case edit(Todo)

        var task: Todo? {
            if case let .edit(task) = self { return task }
            return nil
        }
    }

    let controller: DesktopWidgetController
    let model: TaskListModel
    let settings: ReminderShortcutSettings

    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.calendar) private var calendar
    @AppStorage("strikeCompletedOnHome") private var strikeCompletedOnHome = false
    @AppStorage("homeCompletedRetentionDays") private var retentionDays = 0
    @AppStorage("desktopWidgetSelectedDates") private var storedDates = Data()

    @State private var filter: DesktopFilter = .pending
    @State private var searchQuery = ""
    @State private var showingSearch = false
    @State private var dates = TaskDatePresentation()
    @State private var editor: Editor?
    @State private var showingDatePicker = false
    @State private var showingOpacityPicker = false
    @State private var draft = ""
    @State private var saveMessage: String?
    @State private var errorMessage: String?
    @State private var recentlyDeleted: TaskListModel.DeletedTask?
    @State private var undoHideTask: Task<Void, Never>?
    @FocusState private var composerFocused: Bool
    @FocusState private var searchFocused: Bool

    private let cornerRadius: CGFloat = 18

    private var effectiveScheme: ColorScheme {
        controller.appearance.colorScheme ?? systemScheme
    }

    private var isDark: Bool { effectiveScheme == .dark }
    private var palette: AppPalette { settings.theme.palette(for: effectiveScheme) }
    private var accent: Color { palette.accent.swatch }
    private var ink: Color { palette.text.swatch }
    private var secondaryInk: Color { palette.secondaryText }
    private var glassAlpha: Double { min(1.0, controller.opacity * 1.4) }
    private var backgroundTintAlpha: Double { controller.opacity * 0.94 }
    private var borderAlpha: Double {
        max(0.05, controller.opacity * (isDark ? 0.20 : 0.16))
    }
    private var surface: Color {
        let factor = isDark ? 0.72 : 0.85
        return palette.surface.swatch.opacity(min(0.92, max(0.16, controller.opacity * factor)))
    }
    private var trimmedSearch: String { searchQuery.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        Group {
            if let editor {
                TaskEditor(task: editor.task, draft: draft, closeDockEditor: { self.editor = nil }) { title, reminder, day, note, priority in
                    saveTask(id: editor.task?.id, title: title, reminder: reminder, day: day, note: note, priority: priority)
                }
                .environment(settings)
            } else {
                listContent
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            DesktopWidgetGlass(radius: cornerRadius, scheme: effectiveScheme, alpha: glassAlpha)
                .overlay {
                    shape.fill(palette.background.swatch.opacity(backgroundTintAlpha))
                        .allowsHitTesting(false)
                }
        }
        .overlay {
            shape.strokeBorder(ink.opacity(borderAlpha), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .bottomTrailing) {
            if !controller.isLocked && editor == nil {
                resizeGrip
                    .padding(6)
                    .allowsHitTesting(false)
            }
        }
        .clipShape(shape)
        .environment(\.colorScheme, effectiveScheme)
        .environment(\.appPalette, palette)
        .foregroundStyle(ink)
        .tint(accent)
        .allowsWindowActivationEvents()
    }

    private var listContent: some View {
        TimelineView(.everyMinute) { context in
            let now = context.date
            let groups = currentGroups(at: now)

            VStack(alignment: .leading, spacing: 10) {
                topBar(now: now)
                filterBar

                if showingSearch {
                    searchBar
                }

                listBody(groups: groups, now: now)

                if let deleted = recentlyDeleted {
                    undoBar(deleted)
                } else if let message = errorMessage ?? saveMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(errorMessage == nil ? secondaryInk : .red)
                        .padding(.horizontal, 4)
                }

                composer
            }
        }
    }

    private func currentGroups(at now: Date) -> [TaskDateGroup] {
        let visible = visibleTasks(at: now)
        let rawGroups = TaskDateGroup.groups(
            for: visible,
            now: now,
            calendar: calendar,
            additionalDay: dates.additionalDay,
            visibleDays: selectedDays.isEmpty ? nil : selectedDays
        )
        return (!trimmedSearch.isEmpty || filter == .completed)
            ? rawGroups.filter { !$0.tasks.isEmpty }
            : rawGroups
    }

    @ViewBuilder
    private func listBody(groups: [TaskDateGroup], now: Date) -> some View {
        if model.loadFailed {
            emptyState(symbol: "exclamationmark.circle", title: "清单暂不可用", detail: "请返回应用后再试一次。")
        } else if !trimmedSearch.isEmpty && groups.isEmpty {
            emptyState(symbol: "magnifyingglass", title: "没有找到匹配的待办", detail: "换个关键词试试，或按 Esc 清除搜索。")
        } else if filter == .completed && groups.isEmpty {
            emptyState(symbol: "checkmark.circle", title: "还没有完成的待办", detail: "勾选后的待办会出现在这里。")
        } else {
            dateSections(groups: groups, now: now)
        }
    }

    private func dateSections(groups: [TaskDateGroup], now: Date) -> some View {
        TaskDateSections(
            groups: groups,
            now: now,
            tint: accent,
            dates: $dates,
            compact: true,
            removeDay: selectedDays.isEmpty ? nil : { (date: Date) in removeDate(date) },
            move: { (id: UUID, group: TaskDateGroup.ID) in
                let moved = model.moveTask(id, to: group.day, calendar: calendar)
                saveMessage = nil
                errorMessage = moved ? nil : "无法更改待办日期。请选择其他日期，或稍后再试。"
                if moved { dates.reveal(group) }
            },
            row: { (task: Todo) in
                self.row(task, now: now)
            }
        )
        .frame(maxHeight: .infinity)
    }

    private func visibleTasks(at now: Date) -> [Todo] {
        let base: [Todo] = if filter == .pending {
            model.homeTasks(
                at: now,
                includeCompleted: strikeCompletedOnHome,
                retentionDays: retentionDays
            )
        } else {
            model.tasks.filter(filter.contains)
        }
        guard !trimmedSearch.isEmpty else { return base }
        return base.filter {
            $0.title.localizedCaseInsensitiveContains(trimmedSearch)
                || ($0.note?.localizedCaseInsensitiveContains(trimmedSearch) ?? false)
        }
    }

    private func topBar(now: Date) -> some View {
        let pendingCount = model.tasks.count { !$0.isDone }
        return HStack(spacing: 6) {
            Image(systemName: "checkmark.square.fill")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text("待办清单")
                .font(.system(size: 15, weight: .semibold))
                .accessibilityAddTraits(.isHeader)

            Text(pendingCount, format: .number)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(accent)
                .padding(.horizontal, 6)
                .padding(.vertical, 1.5)
                .background(accent.opacity(0.14), in: .capsule)

            Spacer(minLength: 4)

            HStack(spacing: 2) {
                headerIconButton(
                    "magnifyingglass",
                    label: showingSearch ? "收起搜索" : "搜索待办",
                    active: showingSearch
                ) {
                    if showingSearch {
                        closeSearch()
                    } else {
                        showingSearch = true
                        searchFocused = true
                    }
                }

                if !selectedDays.isEmpty {
                    headerIconButton("arrow.counterclockwise", label: "显示全部日期") {
                        resetDates(now: now)
                    }
                }

                headerIconButton(
                    "calendar.badge.plus",
                    label: "按日期筛选",
                    active: !selectedDays.isEmpty || showingDatePicker
                ) {
                    showingDatePicker.toggle()
                }
                .popover(isPresented: $showingDatePicker) {
                    let taskDays = Set(
                        model.tasks.lazy
                            .filter { !$0.isDone }
                            .compactMap(\.scheduledDate)
                            .map { calendar.startOfDay(for: $0) }
                    )
                    DockDatePicker(
                        now: now,
                        palette: palette,
                        taskDays: taskDays,
                        selectedDays: Binding(get: { selectedDays }, set: storeDates),
                        reset: { resetDates(now: now) },
                        finish: { showingDatePicker = false }
                    )
                }

                headerIconButton(
                    "drop.halffull",
                    label: "调整透明度",
                    active: showingOpacityPicker
                ) {
                    showingOpacityPicker.toggle()
                }
                .popover(isPresented: $showingOpacityPicker) {
                    OpacityPopover(
                        title: "桌面窗口透明度",
                        palette: palette,
                        opacity: Binding(
                            get: { controller.opacity },
                            set: { controller.setOpacity($0) }
                        )
                    )
                }

                headerIconButton(
                    controller.isLocked ? "lock.fill" : "lock.open",
                    label: controller.isLocked ? "解锁位置与大小" : "锁定位置与大小",
                    active: controller.isLocked
                ) {
                    controller.setLocked(!controller.isLocked)
                }

                headerIconButton(
                    controller.appearance.symbol,
                    label: "外观：\(controller.appearance.title)（点按切换）"
                ) {
                    controller.cycleAppearance()
                }

                headerIconButton("arrow.up.forward.app", label: "打开主窗口") {
                    controller.openMainWindow()
                }

                headerIconButton("xmark", label: "隐藏桌面小组件") {
                    controller.setVisible(false)
                }
            }
        }
        .frame(height: 24)
    }

    private var filterBar: some View {
        HStack(spacing: 4) {
            ForEach(DesktopFilter.allCases) { item in
                let selected = filter == item
                let count = model.tasks.count(where: item.contains)
                Button {
                    filter = item
                    saveMessage = nil
                    errorMessage = nil
                } label: {
                    HStack(spacing: 4) {
                        Text(item.rawValue)
                        Text(count, format: .number)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(selected ? accent : secondaryInk.opacity(0.8))
                    }
                    .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? accent : secondaryInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 26)
                    .background(selected ? accent.opacity(0.14) : ink.opacity(0.045), in: .rect(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(selected ? accent.opacity(0.32) : .clear, lineWidth: 0.7)
                            .allowsHitTesting(false)
                    }
                    .contentShape(.rect(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(secondaryInk)
                .accessibilityHidden(true)
            TextField("搜索待办标题或备注…", text: $searchQuery)
                .font(.system(size: 12))
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .onExitCommand { closeSearch() }
            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(secondaryInk)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空搜索")
            }
            Button("取消") { closeSearch() }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(secondaryInk)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .dockInputSurface(tint: accent, fill: surface, focused: searchFocused)
    }

    private func closeSearch() {
        searchQuery = ""
        showingSearch = false
        searchFocused = false
    }

    private func headerIconButton(
        _ symbol: String,
        label: LocalizedStringResource,
        active: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(active ? accent : secondaryInk)
                .frame(width: 22, height: 22)
                .background(active ? accent.opacity(0.14) : .clear, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    private var civilCalendar: Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }

    private var selectedDays: Set<Date> {
        let entries = (try? JSONDecoder().decode([DateComponents].self, from: storedDates)) ?? []
        let gregorian = civilCalendar
        let today = calendar.startOfDay(for: .now)
        return Set(
            entries
                .compactMap { gregorian.date(from: $0) }
                .map { calendar.startOfDay(for: $0) }
                .filter { $0 >= today }
        )
    }

    private func removeDate(_ date: Date) {
        storeDates(selectedDays.subtracting([date]))
    }

    private func resetDates(now: Date) {
        storeDates([])
        dates = TaskDatePresentation()
        dates.reveal(.day(calendar.startOfDay(for: now)))
    }

    private func storeDates(_ days: Set<Date>) {
        let gregorian = civilCalendar
        let entries = days.sorted().map { gregorian.dateComponents([.year, .month, .day], from: $0) }
        guard let data = try? JSONEncoder().encode(entries) else { return }
        storedDates = data
        saveMessage = nil
        if let current = dates.jump?.group.day, !calendar.isDateInToday(current), !days.contains(current) {
            dates.clearJump()
        }
    }

    private func row(_ task: Todo, now: Date) -> some View {
        let priorityStyle = settings.display.priorityStyle
        let cardShape = RoundedRectangle(cornerRadius: 10)
        return HStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    Button {
                        let saved = model.setDone(task, to: !task.isDone, reportError: false)
                        saveMessage = nil
                        errorMessage = saved ? nil : "无法保存待办，请重试。"
                    } label: {
                        Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 15))
                            .foregroundStyle(task.isDone ? accent : secondaryInk)
                            .frame(width: 24, height: 25)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(task.isDone ? "恢复待办：\(task.title)" : "完成待办：\(task.title)")

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            if priorityStyle == .inline, let priority = task.priority {
                                PriorityInlineBadge(priority: priority, isDone: task.isDone, compact: true)
                            }
                            Text(task.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(task.isDone ? secondaryInk : ink)
                                .strikethrough(task.isDone)
                                .lineLimit(2)
                                .help(task.title)
                        }
                        if task.reminderAt != nil || task.note != nil {
                            DockDetailTags {
                                if let date = task.reminderAt {
                                    let overdue = date < now && !task.isDone
                                    DetailTag(
                                        symbol: "clock",
                                        tint: overdue ? .red : settings.colors.time.swatch,
                                        compact: true,
                                        stretchesVertically: true
                                    ) {
                                        Text(date, format: .dateTime.month(.defaultDigits).day().hour().minute())
                                    }
                                }
                                if let note = task.note {
                                    DetailTag(
                                        symbol: "note.text",
                                        tint: settings.colors.note.swatch,
                                        compact: true,
                                        lineLimit: 2,
                                        stretchesVertically: true
                                    ) {
                                        Text(note)
                                    }
                                    .help(note)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)

                    if settings.display.showsCountdown, let date = task.reminderAt, !task.isDone {
                        TaskDueCountdown(date: date)
                            .frame(width: 79, alignment: .trailing)
                            .padding(.vertical, 3)
                    }
                }

                Button {
                    openEditor(.edit(task))
                } label: {
                    let shape = RoundedRectangle(cornerRadius: 6)
                    Image(systemName: "pencil")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(accent)
                        .frame(width: 27, height: 25)
                        .background(accent.opacity(0.11), in: shape)
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("编辑待办：\(task.title)")
                .help("编辑待办")
            }
            .padding(6)
            .background {
                cardShape.fill(surface)
                if priorityStyle == .cardTint, let priority = task.priority {
                    cardShape.fill(priority.tint.opacity(task.isDone ? 0.08 : 0.22))
                }
            }
            .overlay {
                if priorityStyle == .cardTint, let priority = task.priority {
                    cardShape
                        .strokeBorder(priority.tint.opacity(task.isDone ? 0.22 : 0.58), lineWidth: 1.1)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(.rect(cornerRadius: 10))

            if priorityStyle == .edgeTag {
                if let priority = task.priority {
                    PriorityEdgeTab(priority: priority, isDone: task.isDone, compact: true)
                } else {
                    Color.clear
                        .frame(width: PriorityEdgeTab.width(compact: true), height: 1)
                        .accessibilityHidden(true)
                }
            }
        }
        .contextMenu {
            taskContextMenu(task)
        }
    }

    @ViewBuilder
    private func taskContextMenu(_ task: Todo) -> some View {
        Button("编辑待办…", systemImage: "pencil") { openEditor(.edit(task)) }
        Button(task.isDone ? "标记为未完成" : "标记为已完成", systemImage: task.isDone ? "arrow.uturn.backward.circle" : "checkmark.circle") {
            let saved = model.setDone(task, to: !task.isDone, reportError: false)
            saveMessage = nil
            errorMessage = saved ? nil : "无法保存待办，请重试。"
        }
        Menu("优先级", systemImage: "flag") {
            ForEach(TaskPriority.allCases) { level in
                Button {
                    let saved = model.setPriority(task.id, to: level, reportError: false)
                    saveMessage = nil
                    errorMessage = saved ? nil : "无法保存优先级，请重试。"
                } label: {
                    if task.priority == level {
                        Label(level.title, systemImage: "checkmark")
                    } else {
                        Text(level.title)
                    }
                }
            }
            Divider()
            Button {
                let saved = model.setPriority(task.id, to: nil, reportError: false)
                saveMessage = nil
                errorMessage = saved ? nil : "无法保存优先级，请重试。"
            } label: {
                if task.priority == nil {
                    Label("无优先级", systemImage: "checkmark")
                } else {
                    Text("无优先级")
                }
            }
        }
        Divider()
        Button("删除", systemImage: "trash", role: .destructive) {
            deleteTask(task.id)
        }
    }

    private func deleteTask(_ id: UUID) {
        if let deleted = model.deleteReturning(id, reportError: false) {
            saveMessage = nil
            errorMessage = nil
            undoHideTask?.cancel()
            recentlyDeleted = deleted
            undoHideTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled else { return }
                recentlyDeleted = nil
            }
        } else {
            saveMessage = nil
            errorMessage = "无法删除待办，请重试。"
        }
    }

    private func undoBar(_ deleted: TaskListModel.DeletedTask) -> some View {
        HStack(spacing: 8) {
            Text("已删除「\(deleted.task.title)」")
                .font(.caption)
                .lineLimit(1)
            Spacer(minLength: 4)
            Button("撤销") {
                undoHideTask?.cancel()
                undoHideTask = nil
                model.restore(deleted, reportError: false)
                recentlyDeleted = nil
            }
            .buttonStyle(.plain)
            .font(.caption.weight(.semibold))
            .foregroundStyle(accent)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(surface, in: .rect(cornerRadius: 8))
    }

    private var composer: some View {
        HStack(spacing: 8) {
            TextField("添加待办，回车快速记到今天…", text: $draft)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($composerFocused)
                .onSubmit(quickAddTask)
                .onExitCommand { composerFocused = false }

            Button("详细", systemImage: "plus") { openEditor(.new) }
                .buttonStyle(ThemeButtonStyle(prominent: true))
                .controlSize(.small)
                .help("打开完整编辑面板，设置优先级、提醒时间和备注")
        }
        .padding(.horizontal, 9)
        .frame(minHeight: 35)
        .dockInputSurface(tint: accent, fill: surface, focused: composerFocused)
    }

    private func quickAddTask() {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            openEditor(.new)
            return
        }
        let today = calendar.startOfDay(for: .now)
        if !saveTask(id: nil, title: trimmed, reminder: nil, day: today, note: "", priority: nil) {
            errorMessage = "无法保存待办，请重试。"
        }
    }

    private func openEditor(_ destination: Editor) {
        showingDatePicker = false
        showingOpacityPicker = false
        saveMessage = nil
        composerFocused = false
        editor = destination
    }

    private func saveTask(
        id: UUID?, title: String, reminder: Date?, day: Date?, note: String, priority: TaskPriority? = nil
    ) -> Bool {
        guard model.saveTask(id: id, title: title, reminder: reminder, day: day, note: note, priority: priority) else {
            return false
        }
        if id == nil {
            draft = ""
            if filter == .completed { filter = .pending }
        }
        errorMessage = nil
        if let day = (reminder ?? day).map({ calendar.startOfDay(for: $0) }) {
            if selectedDays.isEmpty || day <= calendar.startOfDay(for: .now) || selectedDays.contains(day) {
                dates.reveal(.day(day))
            } else {
                let label = day.formatted(.dateTime.month().day().locale(Locale(identifier: "zh_CN")))
                saveMessage = "已保存到\(label)"
            }
        } else {
            dates.reveal(.unscheduled)
        }
        return true
    }

    private func emptyState(symbol: String, title: String, detail: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resizeGrip: some View {
        Path { path in
            path.move(to: CGPoint(x: 9, y: 2))
            path.addLine(to: CGPoint(x: 2, y: 9))
            path.move(to: CGPoint(x: 9, y: 6))
            path.addLine(to: CGPoint(x: 6, y: 9))
        }
        .stroke(secondaryInk.opacity(0.45), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
        .frame(width: 10, height: 10)
        .accessibilityHidden(true)
    }
}

private struct DesktopWidgetGlass: NSViewRepresentable {
    let radius: CGFloat
    let scheme: ColorScheme
    let alpha: Double

    func makeNSView(context: Context) -> GlassView {
        let view = GlassView(radius: radius)
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.alphaValue = alpha
        view.isHidden = alpha <= 0.001
        return view
    }

    func updateNSView(_ view: GlassView, context: Context) {
        view.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        view.alphaValue = alpha
        view.isHidden = alpha <= 0.001
    }

    final class GlassView: NSVisualEffectView {
        init(radius: CGFloat) {
            super.init(frame: .zero)
            let side = radius * 2 + 1
            let mask = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
                NSColor.white.setFill()
                NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
                return true
            }
            mask.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
            mask.resizingMode = .stretch
            maskImage = mask
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }
    }
}
