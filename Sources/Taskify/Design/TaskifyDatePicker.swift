import AppKit
import Foundation
import SwiftUI

enum TaskifyDatePickerStyle: Equatable, Hashable, Sendable {
    /// Standalone elevated stationery card (e.g. on recessed inspector surfaces).
    case card
    /// Softly recessed stationery tray (e.g. inside an already-elevated modal sheet).
    case recessed
    /// Borderless embedded layout for use inside an existing bordered panel.
    case embedded
}

// MARK: - Date-Only Picker

struct TaskifyDatePicker<TrailingAccessory: View>: View {
    @Binding var selection: Date
    private let externalIsExpanded: Binding<Bool>?
    private let referenceDate: Date
    private let calendar: Calendar
    private let locale: Locale
    private let style: TaskifyDatePickerStyle
    private let expandsTriggerToFullWidth: Bool
    private let accessibilityLabel: String
    private let trailingAccessory: TrailingAccessory

    @ViewState private var internalIsExpanded: Bool
    @ViewState private var displayedMonth: Date

    init(
        selection: Binding<Date>,
        isExpanded: Binding<Bool>? = nil,
        initiallyExpanded: Bool = false,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        style: TaskifyDatePickerStyle = .card,
        expandsTriggerToFullWidth: Bool = false,
        accessibilityLabel: String = "Due date",
        @ViewBuilder trailingAccessory: () -> TrailingAccessory
    ) {
        self._selection = selection
        self.externalIsExpanded = isExpanded
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.style = style
        self.expandsTriggerToFullWidth = expandsTriggerToFullWidth
        self.accessibilityLabel = accessibilityLabel
        self.trailingAccessory = trailingAccessory()
        _internalIsExpanded = ViewState(wrappedValue: initiallyExpanded)
        _displayedMonth = ViewState(
            wrappedValue: CalendarMonthGrid.monthStart(for: selection.wrappedValue, calendar: calendar)
        )
    }

    private var isExpanded: Bool {
        externalIsExpanded?.wrappedValue ?? internalIsExpanded
    }

    private func setExpanded(_ expanded: Bool) {
        withAnimation(TaskifyTheme.Animation.smooth) {
            if let externalIsExpanded {
                externalIsExpanded.wrappedValue = expanded
            } else {
                internalIsExpanded = expanded
            }
        }
    }

    private var formattedTrigger: String {
        TaskifyDatePickerHelpers.formatDateTrigger(
            selection,
            referenceDate: referenceDate,
            calendar: calendar,
            locale: locale
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: style == .embedded ? 6 : 7) {
            HStack(alignment: .center, spacing: TaskifyTheme.Spacing.xs) {
                TaskifyPickerTriggerButton(
                    systemImage: "calendar",
                    iconTone: .date,
                    title: formattedTrigger,
                    isExpanded: isExpanded,
                    expandsToFullWidth: expandsTriggerToFullWidth,
                    isEmbedded: style == .embedded,
                    accessibilityLabel: "\(accessibilityLabel), \(formattedTrigger)"
                ) {
                    setExpanded(!isExpanded)
                }

                trailingAccessory
            }

            if isExpanded {
                TaskifyCalendarPickerCard(
                    selection: selection,
                    displayedMonth: $displayedMonth,
                    referenceDate: referenceDate,
                    calendar: calendar,
                    locale: locale,
                    style: style,
                    isCompactWidth: expandsTriggerToFullWidth,
                    onSelectDay: { day in
                        let updated = TaskifyDatePickerHelpers.selectingCalendarDay(
                            day,
                            preservingTimeFrom: selection,
                            calendar: calendar
                        )
                        selection = updated
                        displayedMonth = CalendarMonthGrid.monthStart(for: updated, calendar: calendar)
                        setExpanded(false)
                    }
                )
                .frame(maxWidth: expandsTriggerToFullWidth ? .infinity : 254, alignment: .leading)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .onChange(of: selection) { _, newValue in
            let targetMonth = CalendarMonthGrid.monthStart(for: newValue, calendar: calendar)
            if !calendar.isDate(targetMonth, equalTo: displayedMonth, toGranularity: .month) {
                displayedMonth = targetMonth
            }
        }
    }
}

extension TaskifyDatePicker where TrailingAccessory == EmptyView {
    init(
        selection: Binding<Date>,
        isExpanded: Binding<Bool>? = nil,
        initiallyExpanded: Bool = false,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        style: TaskifyDatePickerStyle = .card,
        expandsTriggerToFullWidth: Bool = false,
        accessibilityLabel: String = "Due date"
    ) {
        self.init(
            selection: selection,
            isExpanded: isExpanded,
            initiallyExpanded: initiallyExpanded,
            referenceDate: referenceDate,
            calendar: calendar,
            locale: locale,
            style: style,
            expandsTriggerToFullWidth: expandsTriggerToFullWidth,
            accessibilityLabel: accessibilityLabel,
            trailingAccessory: { EmptyView() }
        )
    }
}

// MARK: - Date + Time Picker (Reminders)

struct TaskifyDateTimePicker: View {
    @Binding var selection: Date
    private let externalIsExpanded: Binding<Bool>?
    private let referenceDate: Date
    private let calendar: Calendar
    private let locale: Locale
    private let style: TaskifyDatePickerStyle
    private let expandsTriggerToFullWidth: Bool
    private let accessibilityLabel: String

    @ViewState private var internalIsExpanded: Bool
    @ViewState private var displayedMonth: Date
    @ViewState private var usesFineMinuteStep = false

    init(
        selection: Binding<Date>,
        isExpanded: Binding<Bool>? = nil,
        initiallyExpanded: Bool = false,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        style: TaskifyDatePickerStyle = .card,
        expandsTriggerToFullWidth: Bool = false,
        accessibilityLabel: String = "Remind at"
    ) {
        self._selection = selection
        self.externalIsExpanded = isExpanded
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.style = style
        self.expandsTriggerToFullWidth = expandsTriggerToFullWidth
        self.accessibilityLabel = accessibilityLabel
        _internalIsExpanded = ViewState(wrappedValue: initiallyExpanded)
        _displayedMonth = ViewState(
            wrappedValue: CalendarMonthGrid.monthStart(for: selection.wrappedValue, calendar: calendar)
        )
    }

    private var isExpanded: Bool {
        externalIsExpanded?.wrappedValue ?? internalIsExpanded
    }

    private func setExpanded(_ expanded: Bool) {
        withAnimation(TaskifyTheme.Animation.smooth) {
            if let externalIsExpanded {
                externalIsExpanded.wrappedValue = expanded
            } else {
                internalIsExpanded = expanded
            }
        }
    }

    private var formattedTrigger: String {
        TaskifyDatePickerHelpers.formatDateTimeTrigger(
            selection,
            referenceDate: referenceDate,
            calendar: calendar,
            locale: locale
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: style == .embedded ? 6 : 7) {
            TaskifyPickerTriggerButton(
                systemImage: "bell",
                iconTone: .reminder,
                title: formattedTrigger,
                isExpanded: isExpanded,
                expandsToFullWidth: expandsTriggerToFullWidth,
                isEmbedded: style == .embedded,
                accessibilityLabel: "\(accessibilityLabel), \(formattedTrigger)"
            ) {
                setExpanded(!isExpanded)
            }

            if isExpanded {
                ViewThatFits(in: .horizontal) {
                    sideBySideCard
                    stackedCard
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .onChange(of: selection) { _, newValue in
            let targetMonth = CalendarMonthGrid.monthStart(for: newValue, calendar: calendar)
            if !calendar.isDate(targetMonth, equalTo: displayedMonth, toGranularity: .month) {
                displayedMonth = targetMonth
            }
        }
    }

    private var sideBySideCard: some View {
        TaskifyPickerCardContainer(style: style) {
            HStack(alignment: .top, spacing: 0) {
                TaskifyCalendarMonthPane(
                    selection: selection,
                    displayedMonth: $displayedMonth,
                    referenceDate: referenceDate,
                    calendar: calendar,
                    locale: locale,
                    isCompact: true,
                    onSelectDay: handleDaySelection
                )
                .frame(width: 228)

                TaskifyHairline(.vertical)

                TaskifyTimePickerPane(
                    selection: $selection,
                    usesFineMinuteStep: $usesFineMinuteStep,
                    calendar: calendar,
                    layout: .column
                )
                .frame(width: 195)
            }
        }
        .fixedSize(horizontal: true, vertical: true)
    }

    private var stackedCard: some View {
        TaskifyPickerCardContainer(style: style) {
            VStack(alignment: .leading, spacing: 0) {
                TaskifyCalendarMonthPane(
                    selection: selection,
                    displayedMonth: $displayedMonth,
                    referenceDate: referenceDate,
                    calendar: calendar,
                    locale: locale,
                    isCompact: true,
                    horizontalPadding: style == .embedded ? 1 : 10,
                    onSelectDay: handleDaySelection
                )

                TaskifyHairline(.horizontal)

                TaskifyTimePickerPane(
                    selection: $selection,
                    usesFineMinuteStep: $usesFineMinuteStep,
                    calendar: calendar,
                    layout: .compactRow,
                    horizontalPadding: style == .embedded ? 1 : 10
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func handleDaySelection(_ day: Date) {
        let updated = TaskifyDatePickerHelpers.selectingCalendarDay(
            day,
            preservingTimeFrom: selection,
            calendar: calendar
        )
        withAnimation(TaskifyTheme.Animation.quick) {
            selection = updated
            displayedMonth = CalendarMonthGrid.monthStart(for: updated, calendar: calendar)
        }
    }
}

// MARK: - Standalone Inline Calendar Picker Card

struct TaskifyCalendarPickerCard: View {
    let selection: Date
    @Binding var displayedMonth: Date
    let referenceDate: Date
    let calendar: Calendar
    let locale: Locale
    var style: TaskifyDatePickerStyle = .card
    var isCompactWidth: Bool = false
    let onSelectDay: (Date) -> Void

    var body: some View {
        TaskifyPickerCardContainer(style: style) {
            TaskifyCalendarMonthPane(
                selection: selection,
                displayedMonth: $displayedMonth,
                referenceDate: referenceDate,
                calendar: calendar,
                locale: locale,
                isCompact: isCompactWidth,
                horizontalPadding: style == .embedded ? 2 : 10,
                onSelectDay: onSelectDay
            )
        }
    }
}

// MARK: - Trigger Pill

private enum TaskifyPickerTriggerIconTone {
    case date
    case reminder
}

private struct TaskifyPickerTriggerButton: View {
    @Environment(\.colorScheme) private var colorScheme

    let systemImage: String
    let iconTone: TaskifyPickerTriggerIconTone
    let title: String
    let isExpanded: Bool
    let expandsToFullWidth: Bool
    let isEmbedded: Bool
    let accessibilityLabel: String
    let action: () -> Void

    @ViewState private var isHovered = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(iconColor)
                    .accessibilityHidden(true)

                Text(title)
                    .font(Font.system(size: 12.5, weight: .medium, design: .default).monospacedDigit())
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                    .lineLimit(1)

                if expandsToFullWidth {
                    Spacer(minLength: 4)
                }

                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(
                        isExpanded
                            ? TaskifyTheme.Colors.accent
                            : (isHovered ? TaskifyTheme.Colors.textSecondary : TaskifyTheme.Colors.textTertiary)
                    )
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .animation(TaskifyTheme.Animation.quick, value: isExpanded)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .frame(maxWidth: expandsToFullWidth ? .infinity : nil, alignment: .leading)
            .background(
                ZStack {
                    shape.fill(baseSurfaceFill)
                    if isExpanded {
                        shape.fill(TaskifyTheme.Colors.accentFill.opacity(colorScheme == .dark ? 0.55 : 0.45))
                    } else if isHovered {
                        shape.fill(TaskifyTheme.Colors.hoverFill.opacity(0.75))
                    }
                }
            )
            .overlay(
                shape.strokeBorder(borderColor, lineWidth: 1)
            )
            .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.medium)
            .shadow(
                color: isEmbedded
                    ? .clear
                    : TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                radius: 1.5,
                y: 0.75
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(isExpanded ? "Collapse picker" : "Expand picker")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
    }

    private var baseSurfaceFill: Color {
        if isEmbedded {
            return colorScheme == .dark
                ? TaskifyTheme.Colors.elevatedSurface
                : TaskifyTheme.Colors.inspector
        }
        return TaskifyTheme.Colors.elevatedSurface
    }

    private var iconColor: Color {
        if isExpanded {
            return TaskifyTheme.Colors.accent
        }
        switch iconTone {
        case .date:
            return isHovered ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.textSecondary
        case .reminder:
            return isHovered ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.todayText
        }
    }

    private var borderColor: Color {
        if isExpanded {
            return TaskifyTheme.Colors.accentBorder
        }
        if isHovered {
            return TaskifyTheme.Colors.accentBorder.opacity(0.85)
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.subtleBorder
            : TaskifyTheme.Colors.hairline
    }
}

// MARK: - Card Container

private struct TaskifyPickerCardContainer<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    let style: TaskifyDatePickerStyle
    private let content: Content

    init(
        style: TaskifyDatePickerStyle,
        @ViewBuilder content: () -> Content
    ) {
        self.style = style
        self.content = content()
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.large - 2, style: .continuous)
    }

    var body: some View {
        switch style {
        case .embedded:
            VStack(spacing: 0) {
                TaskifyHairline()
                content
            }

        case .card:
            content
                .background(
                    shape.fill(
                        colorScheme == .dark
                            ? TaskifyTheme.Colors.canvas
                            : TaskifyTheme.Colors.elevatedSurface
                    )
                )
                .clipShape(shape)
                .overlay(
                    shape.strokeBorder(
                        colorScheme == .dark
                            ? TaskifyTheme.Colors.subtleBorder
                            : TaskifyTheme.Colors.hairline,
                        lineWidth: 1
                    )
                )
                .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.large - 2)
                .shadow(
                    color: TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                    radius: 2.5,
                    y: 1
                )

        case .recessed:
            content
                .background(
                    shape.fill(
                        colorScheme == .dark
                            ? TaskifyTheme.Colors.canvas
                            : TaskifyTheme.Colors.inspector
                    )
                )
                .clipShape(shape)
                .overlay(
                    shape.strokeBorder(
                        colorScheme == .dark
                            ? TaskifyTheme.Colors.subtleBorder
                            : TaskifyTheme.Colors.hairline,
                        lineWidth: 1
                    )
                )
        }
    }
}

// MARK: - Calendar Month Pane

private struct TaskifyCalendarMonthPane: View {
    @Environment(\.colorScheme) private var colorScheme

    let selection: Date
    @Binding var displayedMonth: Date
    let referenceDate: Date
    let calendar: Calendar
    let locale: Locale
    var isCompact: Bool = false
    var horizontalPadding: CGFloat = 10
    let onSelectDay: (Date) -> Void

    @ViewState private var isPrevHovered = false
    @ViewState private var isNextHovered = false
    @ViewState private var isTodayHovered = false

    private var grid: CalendarMonthGrid {
        CalendarMonthGrid.generate(
            for: displayedMonth,
            referenceDate: referenceDate,
            calendar: calendar,
            locale: locale
        )
    }

    private var isAlreadyAtToday: Bool {
        calendar.isDate(selection, inSameDayAs: referenceDate)
            && calendar.isDate(displayedMonth, equalTo: referenceDate, toGranularity: .month)
    }

    private var cellHeight: CGFloat {
        isCompact ? 26 : 28
    }

    var body: some View {
        let currentGrid = grid
        let gridHorizontalPadding = max(0, horizontalPadding - 2)

        VStack(alignment: .leading, spacing: 0) {
            monthHeader
                .frame(height: 22)
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 9)
                .padding(.bottom, 8)

            TaskifyHairline()

            weekdayHeader(symbols: currentGrid.weekdaySymbols)
                .padding(.horizontal, gridHorizontalPadding)
                .padding(.top, 7)
                .padding(.bottom, 3)

            VStack(spacing: 2) {
                ForEach(Array(currentGrid.weeks.enumerated()), id: \.offset) { _, week in
                    HStack(spacing: 0) {
                        ForEach(week) { cell in
                            TaskifyCalendarDayButton(
                                cell: cell,
                                isSelected: calendar.isDate(cell.date, inSameDayAs: selection),
                                cellHeight: cellHeight,
                                calendar: calendar,
                                locale: locale
                            ) {
                                onSelectDay(cell.date)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, gridHorizontalPadding)
            .padding(.bottom, 9)
        }
    }

    private var monthHeader: some View {
        HStack(spacing: 6) {
            Text(TaskifyDatePickerHelpers.formatMonthYear(displayedMonth, calendar: calendar, locale: locale))
                .font(Font.system(size: 12.5, weight: .semibold, design: .default))
                .tracking(-0.15)
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            Spacer(minLength: 4)

            todayButton

            monthStepper
        }
    }

    private var todayButton: some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)

        return Button {
            withAnimation(TaskifyTheme.Animation.quick) {
                displayedMonth = CalendarMonthGrid.monthStart(for: referenceDate, calendar: calendar)
            }
            onSelectDay(referenceDate)
        } label: {
            Text("Today")
                .font(Font.system(size: 10.5, weight: .medium, design: .default))
                .foregroundStyle(todayForeground)
                .padding(.horizontal, 7)
                .frame(height: 22)
                .background(shape.fill(todayBackground))
                .overlay(shape.strokeBorder(todayBorder, lineWidth: 1))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isTodayHovered = hovering
            }
        }
        .help("Jump to today")
        .accessibilityLabel("Jump to today")
    }

    private var todayForeground: Color {
        if isAlreadyAtToday {
            return isTodayHovered ? TaskifyTheme.Colors.textSecondary : TaskifyTheme.Colors.textTertiary
        }
        return isTodayHovered ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.textSecondary
    }

    private var todayBackground: Color {
        if isAlreadyAtToday {
            return isTodayHovered ? TaskifyTheme.Colors.hoverFill : TaskifyTheme.Colors.subtleFill
        }
        return isTodayHovered ? TaskifyTheme.Colors.accentFill : TaskifyTheme.Colors.elevatedSurface
    }

    private var todayBorder: Color {
        if isAlreadyAtToday {
            return TaskifyTheme.Colors.hairline
        }
        if isTodayHovered {
            return TaskifyTheme.Colors.accentBorder
        }
        return colorScheme == .dark ? TaskifyTheme.Colors.subtleBorder : TaskifyTheme.Colors.hairline
    }

    private var monthStepper: some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)

        return HStack(spacing: 0) {
            Button {
                withAnimation(TaskifyTheme.Animation.quick) {
                    displayedMonth = CalendarMonthGrid.steppingMonth(by: -1, from: displayedMonth, calendar: calendar)
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(
                        isPrevHovered ? TaskifyTheme.Colors.textPrimary : TaskifyTheme.Colors.textSecondary
                    )
                    .frame(width: 22, height: 22)
                    .background(isPrevHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isPrevHovered = hovering
                }
            }
            .help("Previous month")
            .accessibilityLabel("Previous month")

            TaskifyHairline(.vertical)
                .frame(height: 22)

            Button {
                withAnimation(TaskifyTheme.Animation.quick) {
                    displayedMonth = CalendarMonthGrid.steppingMonth(by: 1, from: displayedMonth, calendar: calendar)
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(
                        isNextHovered ? TaskifyTheme.Colors.textPrimary : TaskifyTheme.Colors.textSecondary
                    )
                    .frame(width: 22, height: 22)
                    .background(isNextHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isNextHovered = hovering
                }
            }
            .help("Next month")
            .accessibilityLabel("Next month")
        }
        .background(shape.fill(TaskifyTheme.Colors.elevatedSurface))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                colorScheme == .dark ? TaskifyTheme.Colors.subtleBorder : TaskifyTheme.Colors.hairline,
                lineWidth: 1
            )
        )
    }

    private func weekdayHeader(symbols: [String]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(symbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol.uppercased(with: locale))
                    .font(Font.system(size: 9.5, weight: .medium, design: .monospaced))
                    .tracking(0.25)
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .frame(height: 16)
            }
        }
    }
}

// MARK: - Day Button

private struct TaskifyCalendarDayButton: View {
    let cell: CalendarDayCell
    let isSelected: Bool
    let cellHeight: CGFloat
    let calendar: Calendar
    let locale: Locale
    let action: () -> Void

    @ViewState private var isHovered = false

    private var pillShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                pillShape
                    .fill(backgroundColor)

                if cell.isToday && !isSelected {
                    pillShape
                        .strokeBorder(TaskifyTheme.Colors.today.opacity(0.55), lineWidth: 1)
                }

                VStack(spacing: 1.5) {
                    Text("\(cell.dayNumber)")
                        .font(
                            Font.system(
                                size: 11.5,
                                weight: (isSelected || cell.isToday) ? .semibold : (isHovered ? .medium : .regular),
                                design: .default
                            )
                            .monospacedDigit()
                        )
                        .foregroundStyle(foregroundColor)

                    if cell.isToday {
                        Circle()
                            .fill(isSelected ? TaskifyTheme.Colors.accentButtonText.opacity(0.9) : TaskifyTheme.Colors.today)
                            .frame(width: 2.5, height: 2.5)
                    }
                }
                .offset(y: cell.isToday ? 0.5 : 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: cellHeight)
            .padding(.horizontal, 1.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var backgroundColor: Color {
        if isSelected {
            return isHovered ? TaskifyTheme.Colors.accentHover : TaskifyTheme.Colors.accent
        }
        if cell.isToday {
            return isHovered
                ? TaskifyTheme.Colors.todayFill.opacity(1.25)
                : TaskifyTheme.Colors.todayFill
        }
        if isHovered {
            return TaskifyTheme.Colors.hoverFill.opacity(cell.isInDisplayedMonth ? 0.95 : 0.65)
        }
        return .clear
    }

    private var foregroundColor: Color {
        if isSelected {
            return TaskifyTheme.Colors.accentButtonText
        }
        if cell.isToday {
            return TaskifyTheme.Colors.todayText
        }
        if cell.isInDisplayedMonth {
            return TaskifyTheme.Colors.textPrimary
        }
        return TaskifyTheme.Colors.textTertiary.opacity(isHovered ? 0.85 : 0.52)
    }

    private var accessibilityLabel: String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        let base = formatter.string(from: cell.date)
        return cell.isToday ? "\(base), today" : base
    }
}

// MARK: - Bespoke Time Picker Pane

private enum TaskifyTimePickerLayout {
    case column
    case compactRow
}

private struct TaskifyTimePickerPane: View {
    @Environment(\.colorScheme) private var colorScheme

    @Binding var selection: Date
    @Binding var usesFineMinuteStep: Bool
    let calendar: Calendar
    let layout: TaskifyTimePickerLayout
    var horizontalPadding: CGFloat = 12

    @ViewState private var isStepModeHovered = false

    private var clock: TaskifyClockComponents {
        TaskifyDatePickerHelpers.clockComponents(from: selection, calendar: calendar)
    }

    private var activePreset: TaskifyTimePreset? {
        TaskifyDatePickerHelpers.matchingPreset(for: selection, calendar: calendar)
    }

    private func effectiveMinuteDelta(direction: Int) -> Int {
        let optionHeld = NSEvent.modifierFlags.contains(.option)
        let step = (usesFineMinuteStep || optionHeld) ? 1 : 5
        return direction * step
    }

    var body: some View {
        switch layout {
        case .column:
            columnLayout
        case .compactRow:
            compactRowLayout
        }
    }

    // MARK: Side-by-Side Column Layout (Wide Modals)

    private var columnLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerRow
                .frame(height: 22)
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 9)
                .padding(.bottom, 8)

            TaskifyHairline()

            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .center, spacing: 5) {
                    TaskifyClockDrumStepper(
                        value: clock.formattedHour,
                        accessibilityUnit: "Hour",
                        onIncrement: { stepHour(by: 1) },
                        onDecrement: { stepHour(by: -1) }
                    )

                    Text(":")
                        .font(Font.system(size: 16, weight: .semibold, design: .monospaced))
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                        .frame(width: 8)
                        .accessibilityHidden(true)

                    TaskifyClockDrumStepper(
                        value: clock.formattedMinute,
                        accessibilityUnit: "Minute",
                        onIncrement: { stepMinute(direction: 1) },
                        onDecrement: { stepMinute(direction: -1) }
                    )

                    Spacer(minLength: 3)

                    TaskifyPeriodSegmentedControl(
                        selectedPeriod: clock.period,
                        axis: .vertical,
                        onSelect: selectPeriod
                    )
                }

                TaskifyHairline()

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        presetPill(.morning, useShortTitle: false)
                        presetPill(.noon, useShortTitle: false)
                    }
                    HStack(spacing: 5) {
                        presetPill(.afternoon, useShortTitle: false)
                        presetPill(.evening, useShortTitle: false)
                    }
                }
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 11)
            .padding(.bottom, 10)
        }
    }

    // MARK: Stacked Compact Row Layout (Narrow Inspector)

    private var compactRowLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            headerRow

            HStack(alignment: .center, spacing: 5) {
                TaskifyInlineStepperPill(
                    value: clock.formattedHour,
                    accessibilityUnit: "Hour",
                    onDecrement: { stepHour(by: -1) },
                    onIncrement: { stepHour(by: 1) }
                )

                Text(":")
                    .font(Font.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                    .accessibilityHidden(true)

                TaskifyInlineStepperPill(
                    value: clock.formattedMinute,
                    accessibilityUnit: "Minute",
                    onDecrement: { stepMinute(direction: -1) },
                    onIncrement: { stepMinute(direction: 1) }
                )

                Spacer(minLength: 4)

                TaskifyPeriodSegmentedControl(
                    selectedPeriod: clock.period,
                    axis: .horizontal,
                    onSelect: selectPeriod
                )
            }

            HStack(spacing: 4) {
                ForEach(TaskifyTimePreset.allCases) { preset in
                    presetPill(preset, useShortTitle: true)
                }
            }
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, 9)
    }

    // MARK: Header & Step Mode Toggle

    private var headerRow: some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.xSmall, style: .continuous)

        return HStack(spacing: 6) {
            Text("TIME")
                .font(Font.system(size: 9.5, weight: .semibold, design: .monospaced))
                .tracking(TaskifyTheme.Tracking.eyebrow)
                .foregroundStyle(TaskifyTheme.Colors.textTertiary)

            Spacer(minLength: 4)

            Button {
                withAnimation(TaskifyTheme.Animation.quick) {
                    usesFineMinuteStep.toggle()
                }
            } label: {
                Text(usesFineMinuteStep ? "±1m" : "±5m")
                    .font(Font.system(size: 10, weight: .medium, design: .monospaced).monospacedDigit())
                    .foregroundStyle(
                        usesFineMinuteStep
                            ? TaskifyTheme.Colors.accent
                            : (isStepModeHovered ? TaskifyTheme.Colors.textSecondary : TaskifyTheme.Colors.textTertiary)
                    )
                    .padding(.horizontal, 5.5)
                    .frame(height: 18)
                    .background(
                        shape.fill(
                            usesFineMinuteStep
                                ? TaskifyTheme.Colors.accentFill
                                : (isStepModeHovered ? TaskifyTheme.Colors.hoverFill : TaskifyTheme.Colors.subtleFill)
                        )
                    )
                    .overlay(
                        shape.strokeBorder(
                            usesFineMinuteStep ? TaskifyTheme.Colors.accentBorder : .clear,
                            lineWidth: 1
                        )
                    )
                    .contentShape(shape)
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isStepModeHovered = hovering
                }
            }
            .help(usesFineMinuteStep ? "Stepping minutes by 1 min (click for 5 min)" : "Stepping minutes by 5 min (click or hold ⌥ for 1 min)")
            .accessibilityLabel("Minute step size")
            .accessibilityValue(usesFineMinuteStep ? "1 minute" : "5 minutes")
        }
    }

    // MARK: Preset Pill

    private func presetPill(_ preset: TaskifyTimePreset, useShortTitle: Bool) -> some View {
        TaskifyTimePresetButton(
            title: useShortTitle ? preset.shortTitle : preset.title,
            isSelected: activePreset == preset
        ) {
            withAnimation(TaskifyTheme.Animation.quick) {
                selection = TaskifyDatePickerHelpers.applyingPreset(preset, to: selection, calendar: calendar)
            }
        }
    }

    // MARK: Actions

    private func stepHour(by delta: Int) {
        withAnimation(TaskifyTheme.Animation.quick) {
            selection = TaskifyDatePickerHelpers.steppingHour(by: delta, on: selection, calendar: calendar)
        }
    }

    private func stepMinute(direction: Int) {
        let delta = effectiveMinuteDelta(direction: direction)
        withAnimation(TaskifyTheme.Animation.quick) {
            selection = TaskifyDatePickerHelpers.steppingMinute(by: delta, on: selection, calendar: calendar)
        }
    }

    private func selectPeriod(_ period: TaskifyTimePeriod) {
        withAnimation(TaskifyTheme.Animation.quick) {
            selection = TaskifyDatePickerHelpers.settingPeriod(period, on: selection, calendar: calendar)
        }
    }
}

// MARK: - Vertical Drum Clock Stepper (Wide Layout)

private struct TaskifyClockDrumStepper: View {
    @Environment(\.colorScheme) private var colorScheme

    let value: String
    let accessibilityUnit: String
    let onIncrement: () -> Void
    let onDecrement: () -> Void

    @ViewState private var isUpHovered = false
    @ViewState private var isDownHovered = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onIncrement) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(isUpHovered ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.textTertiary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 21)
                    .background(isUpHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isUpHovered = hovering
                }
            }
            .accessibilityLabel("Increase \(accessibilityUnit.lowercased())")

            TaskifyHairline()

            Text(value)
                .font(Font.system(size: 17, weight: .semibold, design: .monospaced).monospacedDigit())
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .accessibilityLabel("\(accessibilityUnit) \(value)")

            TaskifyHairline()

            Button(action: onDecrement) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(isDownHovered ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.textTertiary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 21)
                    .background(isDownHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isDownHovered = hovering
                }
            }
            .accessibilityLabel("Decrease \(accessibilityUnit.lowercased())")
        }
        .frame(width: 48)
        .background(shape.fill(TaskifyTheme.Colors.elevatedSurface))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                colorScheme == .dark ? TaskifyTheme.Colors.subtleBorder : TaskifyTheme.Colors.hairline,
                lineWidth: 1
            )
        )
        .taskifyTopRim(cornerRadius: 7)
    }
}

// MARK: - Compact Inline Clock Stepper (Narrow Inspector Layout)

private struct TaskifyInlineStepperPill: View {
    @Environment(\.colorScheme) private var colorScheme

    let value: String
    let accessibilityUnit: String
    let onDecrement: () -> Void
    let onIncrement: () -> Void

    @ViewState private var isMinusHovered = false
    @ViewState private var isPlusHovered = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onDecrement) {
                Image(systemName: "minus")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(isMinusHovered ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.textTertiary)
                    .frame(width: 19, height: 26)
                    .background(isMinusHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isMinusHovered = hovering
                }
            }
            .accessibilityLabel("Decrease \(accessibilityUnit.lowercased())")

            Text(value)
                .font(Font.system(size: 12.5, weight: .semibold, design: .monospaced).monospacedDigit())
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                .frame(minWidth: 22)
                .accessibilityLabel("\(accessibilityUnit) \(value)")

            Button(action: onIncrement) {
                Image(systemName: "plus")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(isPlusHovered ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.textTertiary)
                    .frame(width: 19, height: 26)
                    .background(isPlusHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isPlusHovered = hovering
                }
            }
            .accessibilityLabel("Increase \(accessibilityUnit.lowercased())")
        }
        .background(shape.fill(TaskifyTheme.Colors.elevatedSurface))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                colorScheme == .dark ? TaskifyTheme.Colors.subtleBorder : TaskifyTheme.Colors.hairline,
                lineWidth: 1
            )
        )
    }
}

// MARK: - AM / PM Segmented Pill Toggle

private struct TaskifyPeriodSegmentedControl: View {
    @Environment(\.colorScheme) private var colorScheme

    let selectedPeriod: TaskifyTimePeriod
    let axis: Axis
    let onSelect: (TaskifyTimePeriod) -> Void

    private var outerShape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: axis == .vertical ? 7 : TaskifyTheme.Radius.small,
            style: .continuous
        )
    }

    var body: some View {
        Group {
            if axis == .vertical {
                VStack(spacing: 2) {
                    periodSegment(.am)
                    periodSegment(.pm)
                }
                .padding(2)
                .frame(width: 40, height: 74)
            } else {
                HStack(spacing: 2) {
                    periodSegment(.am)
                    periodSegment(.pm)
                }
                .padding(2)
                .frame(height: 26)
            }
        }
        .background(outerShape.fill(TaskifyTheme.Colors.subtleFill))
        .overlay(
            outerShape.strokeBorder(
                colorScheme == .dark ? TaskifyTheme.Colors.subtleBorder : TaskifyTheme.Colors.hairline,
                lineWidth: 1
            )
        )
    }

    private func periodSegment(_ period: TaskifyTimePeriod) -> some View {
        TaskifyPeriodSegmentButton(
            title: period.title,
            isSelected: selectedPeriod == period,
            isVertical: axis == .vertical
        ) {
            onSelect(period)
        }
    }
}

private struct TaskifyPeriodSegmentButton: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let isSelected: Bool
    let isVertical: Bool
    let action: () -> Void

    @ViewState private var isHovered = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: isVertical ? 5 : 4.5, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Font.system(size: isVertical ? 11 : 10.5, weight: isSelected ? .semibold : .medium, design: .monospaced))
                .foregroundStyle(foregroundColor)
                .frame(maxWidth: isVertical ? .infinity : nil, maxHeight: .infinity)
                .padding(.horizontal, isVertical ? 0 : 6)
                .background(
                    ZStack {
                        if isSelected {
                            shape.fill(TaskifyTheme.Colors.elevatedSurface)
                            shape.fill(TaskifyTheme.Colors.accentFill.opacity(colorScheme == .dark ? 0.68 : 0.45))
                        } else if isHovered {
                            shape.fill(TaskifyTheme.Colors.hoverFill)
                        }
                    }
                )
                .overlay(
                    shape.strokeBorder(
                        isSelected ? TaskifyTheme.Colors.accentBorder : .clear,
                        lineWidth: 1
                    )
                )
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var foregroundColor: Color {
        if isSelected {
            return TaskifyTheme.Colors.accent
        }
        return isHovered ? TaskifyTheme.Colors.textPrimary : TaskifyTheme.Colors.textSecondary
    }
}

// MARK: - Time Preset Pill Button

private struct TaskifyTimePresetButton: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let isSelected: Bool
    let action: () -> Void

    @ViewState private var isHovered = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Font.system(size: 11, weight: isSelected ? .semibold : .medium, design: .default).monospacedDigit())
                .foregroundStyle(foregroundColor)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .frame(maxWidth: .infinity)
                .frame(height: 24)
                .background(shape.fill(backgroundColor))
                .overlay(shape.strokeBorder(borderColor, lineWidth: 1))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .accessibilityLabel("Set time to \(title)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var foregroundColor: Color {
        if isSelected {
            return TaskifyTheme.Colors.accent
        }
        return isHovered ? TaskifyTheme.Colors.textPrimary : TaskifyTheme.Colors.textSecondary
    }

    private var backgroundColor: Color {
        if isSelected {
            return TaskifyTheme.Colors.accentFill
        }
        if isHovered {
            return TaskifyTheme.Colors.hoverFill
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.elevatedSurface.opacity(0.75)
            : TaskifyTheme.Colors.elevatedSurface
    }

    private var borderColor: Color {
        if isSelected {
            return TaskifyTheme.Colors.accentBorder
        }
        return colorScheme == .dark ? TaskifyTheme.Colors.subtleBorder : TaskifyTheme.Colors.hairline
    }
}
