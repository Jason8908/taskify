import Foundation
import SwiftUI

struct CalendarMonthGridView: View {
    @Bindable var viewModel: CalendarViewModel
    let referenceDate: Date
    let calendar: Calendar
    let locale: Locale
    var isAgendaVisible: Bool = true
    var isStackedLayout: Bool = false
    var usesStackedToggleIcon: Bool = false
    var onToggleAgenda: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @ViewState private var isTodayHovered = false
    @ViewState private var isPrevHovered = false
    @ViewState private var isNextHovered = false
    @ViewState private var isAgendaToggleHovered = false

    private var grid: CalendarMonthGrid {
        viewModel.monthGrid(locale: locale)
    }

    private var isAlreadyAtToday: Bool {
        viewModel.isViewingCurrentMonth && viewModel.isTodaySelected
    }

    private var startOfToday: Date {
        calendar.startOfDay(for: referenceDate)
    }

    var body: some View {
        let currentGrid = grid

        VStack(spacing: 0) {
            headerBar

            TaskifyHairline()

            weekdayHeaderRow(symbols: currentGrid.weekdaySymbols)

            TaskifyHairline()

            dayMatrix(weeks: currentGrid.weeks)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.canvas)
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        GeometryReader { proxy in
            let isCompact = proxy.size.width < 420

            HStack(alignment: .center, spacing: TaskifyTheme.Spacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.formattedMonthTitle(locale: locale))
                        .font(
                            isCompact || isStackedLayout
                                ? Font.system(size: 20, weight: .semibold, design: .default)
                                : TaskifyTheme.Typography.pageTitle
                        )
                        .tracking(TaskifyTheme.Tracking.tight)
                        .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)

                    Text(viewModel.formattedMonthSummary())
                        .font(TaskifyTheme.Typography.monoMeta)
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: TaskifyTheme.Spacing.xs)

                HStack(spacing: isCompact ? 6 : TaskifyTheme.Spacing.xs) {
                    todayButton
                    monthStepper
                    if let onToggleAgenda {
                        agendaToggleButton(action: onToggleAgenda)
                    }
                }
                .fixedSize()
            }
            .padding(.horizontal, isCompact ? 16 : 22)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
        }
        .frame(height: isStackedLayout ? 58 : 72)
    }

    private var todayButton: some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)

        return Button {
            withAnimation(TaskifyTheme.Animation.quick) {
                viewModel.jumpToToday()
            }
        } label: {
            Text("Today")
                .font(TaskifyTheme.Typography.caption.weight(.medium))
                .foregroundStyle(todayButtonForeground)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(
                    shape
                        .fill(todayButtonBackground)
                )
                .overlay(
                    shape
                        .strokeBorder(todayButtonBorder, lineWidth: 1)
                )
                .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.small)
                .shadow(
                    color: isAlreadyAtToday
                        ? .clear
                        : TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                    radius: 1,
                    y: 0.75
                )
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isTodayHovered = hovering
            }
        }
        .help("Jump to today (⌘T)")
        .accessibilityLabel("Jump to today")
        .accessibilityHint("Shortcut ⌘T")
    }

    private var todayButtonForeground: Color {
        if isAlreadyAtToday {
            return isTodayHovered
                ? TaskifyTheme.Colors.textSecondary
                : TaskifyTheme.Colors.textTertiary
        }
        return isTodayHovered
            ? TaskifyTheme.Colors.calendar
            : TaskifyTheme.Colors.textPrimary
    }

    private var todayButtonBackground: Color {
        if isAlreadyAtToday {
            return isTodayHovered
                ? TaskifyTheme.Colors.hoverFill
                : TaskifyTheme.Colors.subtleFill
        }
        return isTodayHovered
            ? TaskifyTheme.Colors.calendarFill
            : TaskifyTheme.Colors.elevatedSurface
    }

    private var todayButtonBorder: Color {
        if isAlreadyAtToday {
            return TaskifyTheme.Colors.hairline
        }
        if isTodayHovered {
            return TaskifyTheme.Colors.calendarBorder
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.subtleBorder
            : TaskifyTheme.Colors.hairline
    }

    private var monthStepper: some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)

        return HStack(spacing: 0) {
            Button {
                withAnimation(TaskifyTheme.Animation.quick) {
                    viewModel.previousMonth()
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(
                        isPrevHovered
                            ? TaskifyTheme.Colors.textPrimary
                            : TaskifyTheme.Colors.textSecondary
                    )
                    .frame(width: 26, height: 26)
                    .background(isPrevHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isPrevHovered = hovering
                }
            }
            .help("Previous month (⌘[)")
            .accessibilityLabel("Previous month")
            .accessibilityHint("Shortcut ⌘[")

            TaskifyHairline(.vertical)
                .frame(height: 26)

            Button {
                withAnimation(TaskifyTheme.Animation.quick) {
                    viewModel.nextMonth()
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(
                        isNextHovered
                            ? TaskifyTheme.Colors.textPrimary
                            : TaskifyTheme.Colors.textSecondary
                    )
                    .frame(width: 26, height: 26)
                    .background(isNextHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isNextHovered = hovering
                }
            }
            .help("Next month (⌘])")
            .accessibilityLabel("Next month")
            .accessibilityHint("Shortcut ⌘]")
        }
        .background(
            shape
                .fill(TaskifyTheme.Colors.elevatedSurface)
        )
        .clipShape(shape)
        .overlay(
            shape
                .strokeBorder(
                    colorScheme == .dark
                        ? TaskifyTheme.Colors.subtleBorder
                        : TaskifyTheme.Colors.hairline,
                    lineWidth: 1
                )
        )
        .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.small)
        .shadow(
            color: TaskifyTheme.Elevation.subtle.color(for: colorScheme),
            radius: 1,
            y: 0.75
        )
    }

    private func agendaToggleButton(action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
        let symbolName = usesStackedToggleIcon ? "dock.rectangle" : "sidebar.trailing"
        let title = isAgendaVisible ? "Hide Day Agenda" : "Show Day Agenda"

        return Button(action: action) {
            Image(systemName: symbolName)
                .font(.system(size: 12.5, weight: .regular))
                .foregroundStyle(agendaToggleForeground)
                .frame(width: 28, height: 26)
                .background(
                    shape
                        .fill(agendaToggleBackground)
                )
                .overlay(
                    shape
                        .strokeBorder(agendaToggleBorder, lineWidth: 1)
                )
                .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.small)
                .shadow(
                    color: isAgendaVisible
                        ? .clear
                        : TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                    radius: 1,
                    y: 0.75
                )
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isAgendaToggleHovered = hovering
            }
        }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityValue(isAgendaVisible ? "Shown" : "Hidden")
    }

    private var agendaToggleForeground: Color {
        if isAgendaVisible {
            return TaskifyTheme.Colors.calendar
        }
        return isAgendaToggleHovered
            ? TaskifyTheme.Colors.textPrimary
            : TaskifyTheme.Colors.textSecondary
    }

    private var agendaToggleBackground: Color {
        if isAgendaVisible {
            return isAgendaToggleHovered
                ? TaskifyTheme.Colors.calendarFill
                : TaskifyTheme.Colors.calendarFill.opacity(0.68)
        }
        return isAgendaToggleHovered
            ? TaskifyTheme.Colors.hoverFill
            : TaskifyTheme.Colors.elevatedSurface
    }

    private var agendaToggleBorder: Color {
        if isAgendaVisible {
            return isAgendaToggleHovered
                ? TaskifyTheme.Colors.calendar.opacity(0.45)
                : TaskifyTheme.Colors.calendarBorder
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.subtleBorder
            : TaskifyTheme.Colors.hairline
    }

    // MARK: - Weekday Header Row

    private func weekdayHeaderRow(symbols: [String]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(symbols.enumerated()), id: \.offset) { index, symbol in
                Text(symbol.uppercased(with: locale))
                    .font(TaskifyTheme.Typography.monoMeta)
                    .tracking(TaskifyTheme.Tracking.eyebrow)
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                    .lineLimit(1)
                    .padding(.leading, 8.5)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if index < symbols.count - 1 {
                    Color.clear
                        .frame(width: 1, height: 1)
                }
            }
        }
        .frame(height: isStackedLayout ? 26 : 28)
        .background(TaskifyTheme.Colors.canvas)
    }

    // MARK: - Swiss Hairline Day Matrix

    private func dayMatrix(weeks: [[CalendarDayCell]]) -> some View {
        GeometryReader { proxy in
            let rowCount = max(1, weeks.count)
            let cellWidth = max(1, (proxy.size.width - 6) / 7.0)
            let cellHeight = max(1, proxy.size.height / CGFloat(rowCount))
            let cellSize = CGSize(width: cellWidth, height: cellHeight)

            VStack(spacing: 0) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { rowIndex, week in
                    HStack(spacing: 0) {
                        ForEach(Array(week.enumerated()), id: \.element.id) { colIndex, cell in
                            CalendarDayCellView(
                                cell: cell,
                                summary: viewModel.daySummary(for: cell.date),
                                isSelected: calendar.isDate(cell.date, inSameDayAs: viewModel.selectedDate),
                                isPastDay: cell.date < startOfToday,
                                cellSize: cellSize,
                                showsTrailingHairline: colIndex < week.count - 1,
                                showsBottomHairline: rowIndex < weeks.count - 1,
                                calendar: calendar,
                                locale: locale,
                                onSelect: {
                                    withAnimation(TaskifyTheme.Animation.quick) {
                                        viewModel.selectDate(cell.date)
                                    }
                                }
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
