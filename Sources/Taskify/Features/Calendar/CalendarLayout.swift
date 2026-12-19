import CoreGraphics

enum CalendarPaneMode: Equatable, Hashable, Sendable {
    case gridOnly
    case sideBySide(trailingWidth: CGFloat)
    case stacked(bottomHeight: CGFloat)

    var showsPane: Bool {
        switch self {
        case .gridOnly:
            false
        case .sideBySide, .stacked:
            true
        }
    }

    var isStacked: Bool {
        if case .stacked = self {
            return true
        }
        return false
    }
}

enum CalendarPaneLayout {
    static let sideBySideMinWidth: CGFloat = TaskifyTheme.Layout.calendarSideBySideMinWidth
    static let preferredTrailingWidth: CGFloat = TaskifyTheme.Layout.calendarAgendaWidth

    /// Resolves whether the Calendar detail pane (Day Agenda or Task Inspector) sits beside the month grid,
    /// stacks cleanly beneath a full-width grid at narrower widths, or collapses away completely.
    static func resolve(
        canvasSize: CGSize,
        showsAgenda: Bool,
        hasSelectedTask: Bool
    ) -> CalendarPaneMode {
        guard showsAgenda || hasSelectedTask else {
            return .gridOnly
        }

        if canvasSize.width <= 0 || canvasSize.width >= sideBySideMinWidth {
            return .sideBySide(trailingWidth: preferredTrailingWidth)
        }

        let bottomHeight = stackedPaneHeight(
            forCanvasHeight: canvasSize.height,
            hasSelectedTask: hasSelectedTask
        )
        return .stacked(bottomHeight: bottomHeight)
    }

    static func stackedPaneHeight(
        forCanvasHeight canvasHeight: CGFloat,
        hasSelectedTask: Bool
    ) -> CGFloat {
        let ratio: CGFloat = hasSelectedTask ? 0.48 : 0.33
        let minHeight: CGFloat = hasSelectedTask ? 228 : 164
        let maxHeight: CGFloat = hasSelectedTask ? 336 : 236
        guard canvasHeight > 0 else { return minHeight }

        let proposed = (canvasHeight * ratio).rounded()
        let clamped = min(maxHeight, max(minHeight, proposed))
        let maxShare = (canvasHeight * 0.54).rounded()
        return min(clamped, maxShare)
    }

    /// Returns whether the toggle icon should represent a bottom-docked pane rather than a trailing side pane
    /// for the given canvas width.
    static func usesStackedPresentation(forCanvasWidth canvasWidth: CGFloat) -> Bool {
        canvasWidth > 0 && canvasWidth < sideBySideMinWidth
    }
}
