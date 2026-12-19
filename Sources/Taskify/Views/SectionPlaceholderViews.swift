import Foundation
import SwiftUI

struct CalendarPlaceholderView: View {
    var body: some View {
        SectionPlaceholderContainer {
            SectionHeaderView(
                AppSection.calendar.title,
                subtitle: Self.formattedCurrentMonth()
            )
        } content: {
            EmptyStateView(
                systemImage: AppSection.calendar.systemImage,
                title: "Calendar view coming soon",
                message: "See dated tasks and upcoming deadlines across your week and month."
            )
        }
    }

    private static func formattedCurrentMonth() -> String {
        Date().formatted(.dateTime.month(.wide).year())
    }
}

private struct SectionPlaceholderContainer<Header: View, Content: View>: View {
    private let header: Header
    private let content: Content

    init(
        @ViewBuilder header: () -> Header,
        @ViewBuilder content: () -> Content
    ) {
        self.header = header()
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .frame(maxWidth: TaskifyTheme.Layout.contentMaxWidth, alignment: .leading)
                .padding(.horizontal, TaskifyTheme.Layout.contentHorizontalPadding)
                .padding(.top, TaskifyTheme.Layout.contentVerticalPadding)

            Spacer(minLength: TaskifyTheme.Spacing.lg)

            content

            Spacer(minLength: TaskifyTheme.Spacing.xxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.canvas)
    }
}
