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

struct NotesPlaceholderView: View {
    let noteCount: Int

    var body: some View {
        SectionPlaceholderContainer {
            SectionHeaderView(
                AppSection.notes.title,
                subtitle: "Thoughts and linked references",
                count: noteCount > 0 ? noteCount : nil
            )
        } content: {
            if noteCount == 0 {
                EmptyStateView(
                    systemImage: AppSection.notes.systemImage,
                    title: "No notes yet",
                    message: "Keep standalone notes or attach reference notes directly to your tasks."
                )
            } else {
                EmptyStateView(
                    systemImage: AppSection.notes.systemImage,
                    title: noteCount == 1 ? "1 saved note" : "\(noteCount) saved notes",
                    message: "The Notes workspace is coming next."
                )
            }
        }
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
