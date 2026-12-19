import SwiftUI

struct SectionHeaderView<Trailing: View>: View {
    let title: String
    let subtitle: String?
    let count: Int?
    let showsDivider: Bool
    private let trailing: Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        count: Int? = nil,
        showsDivider: Bool = true,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.count = count
        self.showsDivider = showsDivider
        self.trailing = trailing()
    }

    var body: some View {
        let hasSubtitle = subtitle.map { !$0.isEmpty } ?? false

        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.md) {
            HStack(alignment: hasSubtitle ? .firstTextBaseline : .center, spacing: TaskifyTheme.Spacing.sm) {
                VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xxs) {
                    HStack(alignment: .firstTextBaseline, spacing: TaskifyTheme.Spacing.xs) {
                        Text(title)
                            .font(TaskifyTheme.Typography.pageTitle)
                            .tracking(TaskifyTheme.Tracking.tight)
                            .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                            .lineLimit(1)

                        if let count {
                            Text("\(count)")
                                .font(TaskifyTheme.Typography.sidebarBadge)
                                .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                        }
                    }

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(TaskifyTheme.Typography.callout)
                            .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: TaskifyTheme.Spacing.xs)

                trailing
            }
            .frame(minHeight: 32)
            .frame(height: hasSubtitle ? nil : 32, alignment: .center)

            if showsDivider {
                TaskifyHairline()
            }
        }
    }
}

extension SectionHeaderView where Trailing == EmptyView {
    init(
        _ title: String,
        subtitle: String? = nil,
        count: Int? = nil,
        showsDivider: Bool = true
    ) {
        self.init(
            title,
            subtitle: subtitle,
            count: count,
            showsDivider: showsDivider
        ) {
            EmptyView()
        }
    }
}
