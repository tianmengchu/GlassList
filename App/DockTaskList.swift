import AppKit
import SwiftUI

struct DockTaskList: View {
    private enum Editor {
        case new
        case edit(Todo)

        var task: Todo? {
            if case let .edit(task) = self { return task }
            return nil
        }
    }

    let model: TaskListModel
    let settings: ReminderShortcutSettings
    let draftEditingChanged: (Bool) -> Void
    let datePickerVisibilityChanged: (Bool) -> Void
    let editorVisibilityChanged: (Bool) -> Void

    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.calendar) private var calendar
    @AppStorage("windowDisplayMode") private var displayMode: DisplayMode = .system
    @AppStorage("strikeCompletedOnHome") private var strikeCompletedOnHome = false
    @AppStorage("homeCompletedRetentionDays") private var retentionDays = 0
    @AppStorage("dockSelectedDates") private var storedDates = Data()
    @State private var draft = ""
    @State private var errorMessage: String?
    @State private var dates = TaskDatePresentation()
    @State private var editor: Editor?
    @State private var showingDatePicker = false
    @State private var showingOpacityPicker = false
    @State private var saveMessage: String?
    @State private var recentlyDeleted: TaskListModel.DeletedTask?
    @State private var undoHideTask: Task<Void, Never>?
    @FocusState private var composerFocused: Bool

    private let radius: CGFloat = 20
    private var scheme: ColorScheme { displayMode.colorScheme ?? systemScheme }
    private var palette: AppPalette { settings.theme.palette(for: scheme) }
    private var accent: Color { palette.accent.swatch }
    private var glassAlpha: Double { min(1.0, settings.dockListOpacity * 1.4) }
    private var backgroundTintAlpha: Double { settings.dockListOpacity * 0.94 }
    private var borderAlpha: Double {
        max(0.05, settings.dockListOpacity * (scheme == .dark ? 0.20 : 0.16))
    }
    private var surface: Color {
        let factor = scheme == .dark ? 0.72 : 0.85
        return palette.surface.swatch.opacity(min(0.92, max(0.16, settings.dockListOpacity * factor)))
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            DockGlass(radius: radius, alpha: glassAlpha)
                .overlay { shape.fill(palette.background.swatch.opacity(backgroundTintAlpha)).allowsHitTesting(false) }
        }
        .overlay { shape.strokeBorder(.primary.opacity(borderAlpha)).allowsHitTesting(false) }
        .environment(\.colorScheme, scheme)
        .environment(\.appPalette, palette)
        .foregroundStyle(palette.text.swatch)
        .tint(accent)
        .allowsWindowActivationEvents()
        .onChange(of: composerFocused && !draft.isEmpty) { _, isEditing in draftEditingChanged(isEditing) }
        .onChange(of: editor != nil) { _, isVisible in editorVisibilityChanged(isVisible) }
        .onChange(of: showingDatePicker || showingOpacityPicker) { _, isVisible in datePickerVisibilityChanged(isVisible) }
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            TimelineView(.everyMinute) { context in
                let tasks = model.homeTasks(at: context.date, includeCompleted: strikeCompletedOnHome,
                                           retentionDays: retentionDays)
                VStack(alignment: .leading, spacing: 10) {
                    dateHeader(now: context.date)
                    if model.loadFailed {
                        Text("清单暂不可用")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        let groups = TaskDateGroup.groups(for: tasks, now: context.date, calendar: calendar,
                                                          visibleDays: selectedDays)
                        TaskDateSections(groups: groups, now: context.date, tint: accent, dates: $dates, compact: true,
                                         removeDay: removeDate) { id, group in
                            let moved = model.moveTask(id, to: group.day, calendar: calendar)
                            saveMessage = nil
                            errorMessage = moved ? nil : "无法更改待办日期。请选择其他日期，或稍后再试。"
                            if moved { dates.reveal(group) }
                        } row: { task in
                            row(task, now: context.date)
                        }
                    }
                }
            }
            if let deleted = recentlyDeleted {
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
            } else if let message = errorMessage ?? saveMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(errorMessage == nil ? palette.secondaryText : .red)
                    .padding(.horizontal, 4)
            }
            composer
        }
    }

    private func dateHeader(now: Date) -> some View {
        HStack {
            Text("待办清单")
                .font(.system(size: 16, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("调整透明度", systemImage: "drop.halffull") { showingOpacityPicker.toggle() }
                .labelStyle(.iconOnly)
                .buttonStyle(ThemeButtonStyle())
                .controlSize(.small)
                .help("调整侧边栏透明度")
                .popover(isPresented: $showingOpacityPicker) {
                    OpacityPopover(
                        title: "侧边栏透明度",
                        palette: palette,
                        opacity: Binding(
                            get: { settings.dockListOpacity },
                            set: { settings.setDockListOpacity($0) }
                        )
                    )
                }
            Button("恢复默认显示", systemImage: "arrow.counterclockwise") { resetDates(now: now) }
                .labelStyle(.iconOnly)
                .buttonStyle(ThemeButtonStyle())
                .controlSize(.small)
                .help("恢复默认显示：今天和未安排日期")
            Button("添加日期", systemImage: "calendar.badge.plus") { showingDatePicker.toggle() }
                .font(.caption.weight(.semibold))
                .buttonStyle(ThemeButtonStyle())
                .controlSize(.small)
                .popover(isPresented: $showingDatePicker) {
                    let daySummary = CalendarDaySummary(tasks: model.tasks, calendar: calendar)
                    DockDatePicker(now: now, palette: palette, daySummary: daySummary,
                                   dayStyle: settings.calendarDayStyle,
                                   selectedDays: Binding(get: { selectedDays }, set: storeDates),
                                   reset: { resetDates(now: now) },
                                   finish: { showingDatePicker = false })
                }
        }
        .padding(.horizontal, 4)
    }

    private var civilCalendar: Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }

    /// Days the user explicitly added to the side list (including past days if selected).
    private var selectedDays: Set<Date> {
        let entries = (try? JSONDecoder().decode([DateComponents].self, from: storedDates)) ?? []
        let gregorian = civilCalendar
        return Set(entries.compactMap { gregorian.date(from: $0) }.map { calendar.startOfDay(for: $0) })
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

    private var composer: some View {
        HStack(spacing: 8) {
            TextField("添加待办，回车快速记到今天…", text: $draft)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($composerFocused)
                .onSubmit { quickAddTask() }
                .onExitCommand { composerFocused = false }

            Button("详细", systemImage: "plus") { openEditor(.new) }
                .buttonStyle(ThemeButtonStyle(prominent: true))
                .controlSize(.small)
                .help("打开完整编辑面板，设置提醒时间和备注")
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
        let saved = saveTask(id: nil, title: trimmed, reminder: nil, day: today, note: "")
        if !saved {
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
        guard model.saveTask(id: id, title: title, reminder: reminder, day: day, note: note, priority: priority) else { return false }
        if id == nil { draft = "" }
        errorMessage = nil
        if let day = (reminder ?? day).map({ calendar.startOfDay(for: $0) }) {
            if day <= calendar.startOfDay(for: .now) || selectedDays.contains(day) {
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

    private func row(_ task: Todo, now: Date) -> some View {
        let priorityStyle = settings.display.priorityStyle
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
                            .foregroundStyle(task.isDone ? accent : palette.secondaryText)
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
                                .foregroundStyle(task.isDone ? .secondary : .primary)
                                .strikethrough(task.isDone)
                                .lineLimit(2)
                                .help(task.title)
                        }
                        if task.reminderAt != nil || task.note != nil {
                            DockDetailTags {
                                if let date = task.reminderAt {
                                    let overdue = date < now && !task.isDone
                                    DetailTag(symbol: "clock", tint: overdue ? .red : settings.colors.time.swatch, compact: true,
                                              stretchesVertically: true) {
                                        Text(TaskDateText.reminder(date, relativeTo: now, calendar: calendar))
                                    }
                                }
                                if let note = task.note {
                                    DetailTag(symbol: "note.text", tint: settings.colors.note.swatch, compact: true,
                                              lineLimit: 2, stretchesVertically: true) {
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
                let shape = RoundedRectangle(cornerRadius: 10)
                shape.fill(surface)
                if priorityStyle == .cardTint, let priority = task.priority {
                    shape.fill(priority.tint.opacity(task.isDone ? 0.08 : 0.22))
                }
            }
            .overlay {
                if priorityStyle == .cardTint, let priority = task.priority {
                    RoundedRectangle(cornerRadius: 10)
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
            Button("编辑待办…", systemImage: "pencil") { openEditor(.edit(task)) }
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
                if let deleted = model.deleteReturning(task.id, reportError: false) {
                    saveMessage = nil
                    errorMessage = nil
                    undoHideTask?.cancel()
                    recentlyDeleted = deleted
                    undoHideTask = Task {
                        try? await Task.sleep(for: .seconds(4))
                        guard !Task.isCancelled else { return }
                        recentlyDeleted = nil
                    }
                } else {
                    saveMessage = nil
                    errorMessage = "无法删除待办，请重试。"
                }
            }
        }
    }
}

struct DockDetailTags: Layout {
    private let spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = measure(subviews, width: proposal.width)
        return CGSize(width: sizes.reduce(0) { $0 + $1.width } + spacing * CGFloat(max(0, sizes.count - 1)),
                      height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, size) in zip(subviews, measure(subviews, width: proposal.width)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(width: size.width, height: bounds.height))
            x += size.width + spacing
        }
    }

    private func measure(_ subviews: Subviews, width: CGFloat?) -> [CGSize] {
        var remaining = width
        return subviews.map { subview in
            let size = subview.sizeThatFits(ProposedViewSize(width: remaining, height: nil))
            remaining = remaining.map { max(0, $0 - size.width - spacing) }
            return size
        }
    }
}

struct CalendarDaySummary {
    let pendingDays: Set<Date>
    let completedDays: Set<Date>

    init(tasks: [Todo], calendar: Calendar) {
        var pending = Set<Date>()
        var completed = Set<Date>()
        for task in tasks {
            guard let date = task.scheduledDate else { continue }
            let day = calendar.startOfDay(for: date)
            if task.isDone {
                completed.insert(day)
            } else {
                pending.insert(day)
            }
        }
        pendingDays = pending
        completedDays = completed
    }

    func hasPending(_ day: Date) -> Bool { pendingDays.contains(day) }
    func hasCompleted(_ day: Date) -> Bool { completedDays.contains(day) }
    func hasAny(_ day: Date) -> Bool { pendingDays.contains(day) || completedDays.contains(day) }
}

struct CalendarDayCellLabel: View {
    let dayNumber: Int
    let isToday: Bool
    let isSelected: Bool
    let hasPending: Bool
    let hasCompleted: Bool
    let style: CalendarDayStyle
    let palette: AppPalette
    var height: CGFloat = 31

    private var tint: Color { palette.accent.swatch }
    private var hasAny: Bool { hasPending || hasCompleted }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        let primaryTint = hasPending ? CalendarDayStyle.pendingColor : CalendarDayStyle.completedColor
        let textColor: Color = if !hasAny {
            palette.secondaryText.opacity(0.38)
        } else if style == .cellTint {
            isSelected ? primaryTint : palette.text.swatch
        } else {
            isSelected ? tint : palette.text.swatch
        }
        let backgroundColor: Color = if !hasAny {
            Color.primary.opacity(0.02)
        } else if style == .cellTint {
            primaryTint.opacity(isSelected ? 0.30 : 0.17)
        } else {
            isSelected ? tint.opacity(0.15) : Color.primary.opacity(0.045)
        }
        let checkmarkColor: Color = (hasAny && style == .cellTint) ? primaryTint : tint

        Text(dayNumber, format: .number)
            .font(.system(size: 12, weight: isSelected || (isToday && hasAny) ? .semibold : .regular).monospacedDigit())
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(backgroundColor, in: shape)
            .overlay {
                if hasAny && style == .cellTint {
                    shape
                        .strokeBorder(primaryTint.opacity(isSelected ? 0.85 : 0.45), lineWidth: isSelected ? 1.2 : 0.8)
                        .allowsHitTesting(false)
                } else if isToday && !isSelected {
                    shape
                        .strokeBorder(tint.opacity(hasAny ? 0.5 : 0.35), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundStyle(checkmarkColor)
                        .padding(3)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .bottom) {
                if hasAny && style == .dots {
                    HStack(spacing: 3) {
                        if hasPending {
                            Circle().fill(CalendarDayStyle.pendingColor).frame(width: 5, height: 5)
                        }
                        if hasCompleted {
                            Circle().fill(CalendarDayStyle.completedColor).frame(width: 5, height: 5)
                        }
                    }
                    .padding(.bottom, 3)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                } else if style == .cellTint && hasPending && hasCompleted {
                    Circle().fill(CalendarDayStyle.completedColor)
                        .frame(width: 4, height: 4)
                        .padding(.bottom, 3)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
    }
}

struct CalendarDayLegend: View {
    let style: CalendarDayStyle

    var body: some View {
        HStack(spacing: 12) {
            item(color: CalendarDayStyle.pendingColor, label: "未完成")
            item(color: CalendarDayStyle.completedColor, label: "已完成")
            item(color: Color.primary.opacity(0.20), label: "无待办", muted: true)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }

    private func item(color: Color, label: String, muted: Bool = false) -> some View {
        Label {
            Text(label)
        } icon: {
            if style == .cellTint && !muted {
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(color.opacity(0.24))
                    .overlay {
                        RoundedRectangle(cornerRadius: 2.5)
                            .strokeBorder(color.opacity(0.65), lineWidth: 0.7)
                    }
                    .frame(width: 9, height: 9)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
            }
        }
    }
}

struct DockDatePicker: View {
    let now: Date
    let palette: AppPalette
    let daySummary: CalendarDaySummary
    let dayStyle: CalendarDayStyle
    @Binding var selectedDays: Set<Date>
    let reset: () -> Void
    let finish: () -> Void

    @Environment(\.calendar) private var calendar
    @State private var displayedMonth: Date?

    private var today: Date { calendar.startOfDay(for: now) }
    private var tint: Color { palette.accent.swatch }
    private var monthStart: Date { calendar.dateInterval(of: .month, for: displayedMonth ?? now)?.start ?? today }

    var body: some View {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)
        let tomorrowEnabled = tomorrow.map(daySummary.hasAny) ?? false
        let weekEnabled = !upcomingDaysWithTasks(in: .weekOfYear).isEmpty
        let monthEnabled = !upcomingDaysWithTasks(in: .month).isEmpty

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(monthStart, format: .dateTime.year().month(.wide).locale(Locale(identifier: "zh_CN")))
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                monthButton(-1, label: "上个月", symbol: "chevron.left")
                monthButton(1, label: "下个月", symbol: "chevron.right")
            }

            HStack(spacing: 6) {
                shortcut("明天", systemImage: "sunrise", enabled: tomorrowEnabled) {
                    if let tomorrow {
                        selectedDays.insert(tomorrow)
                        displayedMonth = tomorrow
                    }
                }
                shortcut("本周", systemImage: "calendar", enabled: weekEnabled) { addPeriod(.weekOfYear) }
                shortcut("本月", systemImage: "calendar.circle", enabled: monthEnabled) { addPeriod(.month) }
            }

            monthGrid

            CalendarDayLegend(style: dayStyle)

            Rectangle().fill(palette.text.swatch.opacity(0.1)).frame(height: 1)
                .accessibilityHidden(true)
            HStack(spacing: 10) {
                Text("已添加 \(selectedDays.subtracting([today]).count) 天")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Button("恢复默认", action: reset)
                    .buttonStyle(ThemeButtonStyle())
                Button("完成", action: finish)
                    .buttonStyle(ThemeButtonStyle(prominent: true))
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 310)
        .background(palette.background.swatch)
        .foregroundStyle(palette.text.swatch)
        .tint(tint)
    }

    private var monthGrid: some View {
        var chineseCalendar = calendar
        chineseCalendar.locale = Locale(identifier: "zh_CN")
        let firstWeekday = calendar.firstWeekday
        let weekdayNames = chineseCalendar.veryShortStandaloneWeekdaySymbols
        let leading = (calendar.component(.weekday, from: monthStart) - firstWeekday + 7) % 7
        let days = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 0
        let cellCount = ((leading + days + 6) / 7) * 7
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 4) {
            ForEach(0..<7, id: \.self) { offset in
                Text(weekdayNames[(firstWeekday - 1 + offset) % 7])
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(height: 17)
                    .accessibilityHidden(true)
            }
            ForEach(0..<cellCount, id: \.self) { cell in
                let offset = cell - leading
                if (0..<days).contains(offset), let day = calendar.date(byAdding: .day, value: offset, to: monthStart) {
                    dayButton(calendar.startOfDay(for: day))
                } else {
                    Color.clear.frame(height: 31).accessibilityHidden(true)
                }
            }
        }
    }

    private func dayButton(_ day: Date) -> some View {
        let isToday = day == today
        let isAlreadySelected = selectedDays.contains(day)
        let checked = isToday || isAlreadySelected
        let hasPending = daySummary.hasPending(day)
        let hasCompleted = daySummary.hasCompleted(day)
        let hasAny = hasPending || hasCompleted
        let selection = isToday ? "始终显示" : checked ? "已勾选" : "未勾选"
        let status: String = if hasPending && hasCompleted {
            "有未完成和已完成待办"
        } else if hasPending {
            "有未完成待办"
        } else if hasCompleted {
            "仅有已完成待办"
        } else {
            "无待办（不可选）"
        }
        return Button {
            if checked { selectedDays.remove(day) } else { selectedDays.insert(day) }
        } label: {
            CalendarDayCellLabel(
                dayNumber: calendar.component(.day, from: day),
                isToday: isToday,
                isSelected: checked,
                hasPending: hasPending,
                hasCompleted: hasCompleted,
                style: dayStyle,
                palette: palette
            )
        }
        .buttonStyle(.plain)
        .disabled(isToday || (!hasAny && !isAlreadySelected))
        .accessibilityLabel(Text(day, format: .dateTime.year().month().day().weekday()))
        .accessibilityValue("\(selection)，\(status)")
        .accessibilityAddTraits(checked ? .isSelected : [])
    }

    private func monthButton(_ offset: Int, label: String, symbol: String) -> some View {
        Button {
            displayedMonth = calendar.date(byAdding: .month, value: offset, to: monthStart)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 25, height: 25)
                .background(.primary.opacity(0.055), in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func shortcut(_ title: String, systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(enabled ? tint : palette.secondaryText.opacity(0.45))
                .frame(maxWidth: .infinity)
                .frame(height: 27)
                .background(enabled ? tint.opacity(0.1) : Color.primary.opacity(0.03), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func upcomingDaysWithTasks(in component: Calendar.Component) -> [Date] {
        guard let period = calendar.dateInterval(of: component, for: now) else { return [] }
        var result: [Date] = []
        var day = calendar.startOfDay(for: period.start)
        while day < period.end {
            if day > today && daySummary.hasAny(day) {
                result.append(day)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            let nextDay = calendar.startOfDay(for: next)
            guard nextDay > day else { break }
            day = nextDay
        }
        return result
    }

    private func addPeriod(_ component: Calendar.Component) {
        let toAdd = upcomingDaysWithTasks(in: component)
        guard !toAdd.isEmpty else { return }
        selectedDays.formUnion(toAdd)
        displayedMonth = now
    }
}

extension View {
    func dockInputSurface(tint: Color, fill: Color, focused: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9)
        return background(fill, in: shape)
            .overlay {
                shape.strokeBorder(focused ? tint.opacity(0.75) : .primary.opacity(0.13))
                    .allowsHitTesting(false)
            }
    }
}

struct OpacityPopover: View {
    let title: String
    let palette: AppPalette
    @Binding var opacity: Double

    private let presets: [(label: String, value: Double)] = [
        ("通透", 0.15),
        ("半透", 0.50),
        ("磨砂", 0.80),
        ("不透明", 1.00)
    ]

    var body: some View {
        let accent = palette.accent.swatch
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(Int(round(opacity * 100)))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Slider(value: $opacity, in: 0...1)

            HStack(spacing: 6) {
                ForEach(presets, id: \.label) { preset in
                    let active = abs(opacity - preset.value) < 0.03
                    Button {
                        opacity = preset.value
                    } label: {
                        Text(preset.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(active ? accent : .primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 26)
                            .background(active ? accent.opacity(0.16) : .primary.opacity(0.06), in: .capsule)
                            .overlay {
                                Capsule()
                                    .strokeBorder(active ? accent.opacity(0.42) : .clear, lineWidth: 0.7)
                                    .allowsHitTesting(false)
                            }
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(width: 224)
    }
}

private struct DockGlass: NSViewRepresentable {
    @Environment(\.colorScheme) private var scheme
    let radius: CGFloat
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
