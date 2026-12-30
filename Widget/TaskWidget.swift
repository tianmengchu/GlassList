import AppIntents
import SwiftUI
import WidgetKit

private extension DisplayMode {
    var next: DisplayMode {
        switch self {
        case .system: .day
        case .day: .night
        case .night: .system
        }
    }
}

struct TaskEntry: TimelineEntry {
    var date = Date.now
    var rows: [Todo] = []
    var pendingCount = 0
    var completedCount = 0
    var appearance: DisplayMode = .system
    var colors = DetailColors()
    var theme = AppTheme()
    var priorityStyle: PriorityDisplayStyle = .inline
    var showsCountdown = true
    var unavailable = false

    var remaining: Int { pendingCount - rows.count }
}

struct TaskProvider: TimelineProvider {
    func placeholder(in context: Context) -> TaskEntry { sample(for: context) }

    func getSnapshot(in context: Context, completion: @escaping (TaskEntry) -> Void) {
        completion(context.isPreview ? sample(for: context) : currentEntry(for: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TaskEntry>) -> Void) {
        let entry = currentEntry(for: context)
        let deadline = entry.date.addingTimeInterval(entry.unavailable ? 900 : 1800)
        var entries = [entry]
        if entry.showsCountdown {
            let dueDates = Set(entry.rows.compactMap(\.reminderAt))
            for due in dueDates.sorted() where due > entry.date && due < deadline {
                var next = entry
                next.date = due
                entries.append(next)
            }
        }
        completion(Timeline(entries: entries, policy: .after(deadline)))
    }

    private func fittedRows(from tasks: [Todo], context: Context) -> [Todo] {
        let family = context.family
        let compact = family == .systemSmall
        let totalHeight = context.displaySize.height > 0
            ? context.displaySize.height
            : (family == .systemLarge ? 344 : 164)
        let outerPadding: CGFloat = compact ? 10 : 12
        let outerSpacing: CGFloat = compact ? 5 : 6
        let rowSpacing: CGFloat = compact ? 4 : 5
        let chromeHeight = outerPadding * 2 + 22 + 13 + outerSpacing * 2
        let budget = max(0, totalHeight - chromeHeight)
        let maxRows = family == .systemLarge ? 6 : 3

        var result: [Todo] = []
        var used: CGFloat = 0
        for task in tasks {
            guard result.count < maxRows else { break }
            let hasDetails = task.scheduledDate != nil || (!compact && task.note != nil)
            let rowHeight: CGFloat = compact ? (hasDetails ? 36 : 27) : (hasDetails ? 40 : 32)
            let addition = result.isEmpty ? rowHeight : (rowSpacing + rowHeight)
            if !result.isEmpty && used + addition > budget { break }
            result.append(task)
            used += addition
        }
        return result
    }

    private func sample(for context: Context) -> TaskEntry {
        let now = Date.now
        var first = Todo("整理今日重点")
        first.priority = .p0
        first.reminderAt = now.addingTimeInterval(45 * 60)
        first.note = "优先完成"

        var second = Todo("确认本周计划")
        second.priority = .p1
        second.scheduledDay = Calendar.current.startOfDay(for: now)

        var third = Todo("回复团队消息")
        third.priority = .p2

        let items = [first, second, third]
        let store = try? TaskStore.shared()
        let theme = (try? store?.loadTheme()) ?? AppTheme()
        let priorityStyle = (try? store?.loadDisplaySettings().priorityStyle) ?? .inline
        return TaskEntry(
            date: now,
            rows: fittedRows(from: items, context: context),
            pendingCount: items.count,
            completedCount: 2,
            appearance: WidgetSize(context.family).appearance(),
            theme: theme,
            priorityStyle: priorityStyle
        )
    }

    private func currentEntry(for context: Context) -> TaskEntry {
        let appearance = WidgetSize(context.family).appearance()
        do {
            let store = try TaskStore.shared()
            let tasks = try store.load()
            let display = (try? store.loadDisplaySettings()) ?? TaskDisplaySettings()
            let theme = (try? store.loadTheme()) ?? AppTheme()
            // Soonest first (overdue at the top), undated tasks last; ties favor higher priority then list order.
            let pending = tasks.filter { !$0.isDone }.enumerated().sorted { lhs, rhs in
                switch (lhs.element.scheduledDate, rhs.element.scheduledDate) {
                case let (left?, right?) where left != right: return left < right
                case (.some, nil): return true
                case (nil, .some): return false
                default: break
                }
                let leftRank = lhs.element.priority?.rawValue ?? Int.max
                let rightRank = rhs.element.priority?.rawValue ?? Int.max
                if leftRank != rightRank { return leftRank < rightRank }
                return lhs.offset < rhs.offset
            }.map(\.element)
            return TaskEntry(
                rows: fittedRows(from: pending, context: context),
                pendingCount: pending.count,
                completedCount: tasks.count - pending.count,
                appearance: appearance,
                colors: (try? store.loadDetailColors()) ?? DetailColors(),
                theme: theme,
                priorityStyle: display.priorityStyle,
                showsCountdown: display.showsCountdown
            )
        } catch {
            return TaskEntry(appearance: appearance, unavailable: true)
        }
    }
}

struct TaskWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let entry: TaskEntry

    private var compact: Bool { family == .systemSmall }
    private var isDark: Bool { (entry.appearance.colorScheme ?? scheme) == .dark }
    private var isFullColor: Bool { rendering == .fullColor }
    private var palette: AppPalette { entry.theme.palette(for: isDark ? .dark : .light) }
    private var ink: Color { isFullColor ? palette.text.swatch : .primary }
    private var secondaryInk: Color { isFullColor ? palette.secondaryText : .secondary }
    private var accent: Color { isFullColor ? palette.accent.swatch : .primary }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 6) {
            header

            if entry.unavailable {
                empty("清单暂不可用", symbol: "exclamationmark.circle")
            } else if entry.rows.isEmpty {
                let allDone = entry.completedCount > 0
                empty(allDone ? "待办全部完成" : "点按添加待办",
                      symbol: allDone ? "checkmark.circle" : "plus.circle")
            } else {
                VStack(alignment: .leading, spacing: compact ? 4 : 5) {
                    ForEach(entry.rows) { task in row(task) }
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
            }

            footer
        }
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(compact ? 10 : 12)
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [palette.background.swatch, palette.sidebar.swatch],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .opacity(reduceTransparency ? 1 : 0.92)
        }
        .widgetURL(entry.pendingCount == 0 && entry.completedCount == 0 && !entry.unavailable
                   ? GlassList.newTaskURL : GlassList.openURL)
    }

    private var header: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.square.fill")
                .font(.system(size: compact ? 12 : 13, weight: .medium))
                .foregroundStyle(accent)
                .widgetAccentable()
                .accessibilityHidden(true)

            Text("一个完美的todolist")
                .font(.system(size: compact ? 11 : 12, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)

            if !compact {
                Link(destination: GlassList.newTaskURL) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(accent)
                        .frame(width: 22, height: 22)
                        .contentShape(.rect)
                }
                .accessibilityLabel("新建待办")
            }

            Button(intent: SetWidgetAppearanceIntent(size: WidgetSize(family), mode: entry.appearance.next)) {
                Image(systemName: entry.appearance.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(width: 22, height: 22)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("外观：\(entry.appearance.title)，点按切换至\(entry.appearance.next.title)"))
        }
        .frame(height: 22)
    }

    @ViewBuilder
    private func row(_ task: Todo) -> some View {
        let cardCorner: CGFloat = compact ? 7 : 9
        let cardShape = RoundedRectangle(cornerRadius: cardCorner)
        let useCardTint = entry.priorityStyle == .cardTint && isFullColor
        let baseFill: Color = isFullColor ? palette.surface.swatch.opacity(isDark ? 0.55 : 0.72) : .primary.opacity(0.08)
        let strokeColor: Color = if useCardTint, let priority = task.priority {
            priority.tint.opacity(0.55)
        } else {
            isFullColor ? palette.text.swatch.opacity(0.08) : .primary.opacity(0.14)
        }
        let strokeWidth: CGFloat = (useCardTint && task.priority != nil) ? 1.0 : 0.6

        let cardContent = HStack(alignment: .center, spacing: compact ? 4 : 6) {
            Button(intent: CompleteTaskIntent(taskID: task.id)) {
                Image(systemName: "circle")
                    .font(.system(size: compact ? 13 : 15, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(width: compact ? 19 : 22, height: compact ? 19 : 22)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("完成待办：\(task.title)")

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if entry.priorityStyle == .inline, let priority = task.priority {
                        PriorityInlineBadge(priority: priority, compact: true, monochrome: !isFullColor)
                    }
                    Text(task.title)
                        .font(.system(size: compact ? 10.5 : 12, weight: .semibold))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !compact, entry.showsCountdown, let due = task.reminderAt {
                        countdown(due).frame(width: 62, alignment: .trailing)
                    }
                }

                if task.scheduledDate != nil || (!compact && task.note != nil) {
                    HStack(spacing: 5) {
                        if let due = task.reminderAt {
                            let clock = Date.FormatStyle.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
                            let short = compact && Calendar.current.isDate(due, inSameDayAs: entry.date)
                            let overdue = due < entry.date
                            Label {
                                if short {
                                    Text(due, format: clock.locale(Locale(identifier: "zh_CN")))
                                } else {
                                    Text(TaskDateText.reminder(due, relativeTo: entry.date))
                                }
                            } icon: {
                                Image(systemName: "clock")
                            }
                            .foregroundStyle(overdue && isFullColor ? Color.red : detailInk(entry.colors.time))
                            .lineLimit(1)
                            .layoutPriority(1)
                        } else if let day = task.scheduledDay {
                            let overdue = day < Calendar.current.startOfDay(for: entry.date)
                            Label {
                                Text(TaskDateText.day(day, relativeTo: entry.date))
                            } icon: {
                                Image(systemName: "calendar")
                            }
                            .foregroundStyle(overdue && isFullColor ? Color.red : detailInk(entry.colors.time))
                            .lineLimit(1)
                            .layoutPriority(1)
                        }
                        if !compact, let note = task.note {
                            Text(note.replacingOccurrences(of: "\n", with: " "))
                                .foregroundStyle(detailInk(entry.colors.note))
                                .lineLimit(1)
                        }
                    }
                    .font(.system(size: compact ? 8.5 : 9, weight: .medium))
                }
            }
        }
        .padding(.horizontal, compact ? 5 : 7)
        .padding(.vertical, compact ? 3.5 : 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            cardShape.fill(baseFill)
            if useCardTint, let priority = task.priority {
                cardShape.fill(priority.tint.opacity(isDark ? 0.24 : 0.14))
            }
        }
        .overlay {
            cardShape.strokeBorder(strokeColor, lineWidth: strokeWidth)
        }

        if entry.priorityStyle == .edgeTag {
            HStack(spacing: 0) {
                cardContent
                if let priority = task.priority {
                    PriorityEdgeTab(priority: priority, compact: true, monochrome: !isFullColor)
                } else {
                    Color.clear
                        .frame(width: PriorityEdgeTab.width(compact: true), height: 1)
                        .accessibilityHidden(true)
                }
            }
        } else {
            cardContent
        }
    }

    private func detailInk(_ choice: DetailColor) -> Color {
        guard isFullColor else { return .primary.opacity(0.78) }
        let mix = isDark ? 0.55 : 0.36
        let base = isDark ? 0.96 : 0.10
        return Color(red: base + (choice.red - base) * mix,
                     green: base + (choice.green - base) * mix,
                     blue: base + (choice.blue - base) * mix)
    }

    private func countdown(_ due: Date) -> some View {
        Group {
            if due > entry.date {
                Text(timerInterval: entry.date...due, countsDown: true)
            } else {
                Text("已到期")
            }
        }
        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
        .foregroundStyle(due <= entry.date && isFullColor ? Color.red : accent)
        .lineLimit(1)
        .minimumScaleFactor(0.78)
        .accessibilityHint("距提醒时间")
    }

    private func empty(_ message: String, symbol: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(message)
                .font(.system(size: 11, weight: .medium))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        HStack(spacing: 5) {
            Text(.currentDate, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: compact ? 40 : 44, alignment: .leading)
            Spacer(minLength: 0)
            if !entry.unavailable {
                Text("待办 \(entry.pendingCount)")
                    .lineLimit(1)
                if !compact {
                    if entry.remaining > 0 {
                        Text("另有 \(entry.remaining) 项")
                            .lineLimit(1)
                    } else if entry.completedCount > 0 {
                        Text("已完成 \(entry.completedCount)")
                            .lineLimit(1)
                    }
                }
            }
        }
        .font(.system(size: compact ? 9 : 10, weight: .medium, design: .monospaced))
        .foregroundStyle(secondaryInk)
        .frame(height: 13)
    }
}

@main
struct TaskWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: GlassList.widgetKind, provider: TaskProvider()) { entry in
            TaskWidgetView(entry: entry)
        }
        .configurationDisplayName("一个完美的todolist")
        .description("在桌面查看待办、优先级、时间和备注，并直接勾选完成。")
        .containerBackgroundRemovable(true)
        .contentMarginsDisabled()
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
