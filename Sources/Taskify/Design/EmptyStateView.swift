import SwiftUI

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    let actionTitle: String?
    let action: (() -> Void)?

    init(
        systemImage: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        VStack(spacing: TaskifyTheme.Spacing.md) {
            ZStack {
                Circle()
                    .fill(TaskifyTheme.Colors.subtleFill)
                    .overlay(
                        Circle()
                            .strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 1)
                    )
                    .frame(width: 52, height: 52)

                Image(systemName: systemImage)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
            }
            .accessibilityHidden(true)

            VStack(spacing: TaskifyTheme.Spacing.xxs + 2) {
                Text(title)
                    .font(TaskifyTheme.Typography.sectionTitle)
                    .tracking(TaskifyTheme.Tracking.snug)
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)

                Text(message)
                    .font(TaskifyTheme.Typography.body)
                    .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .padding(.top, TaskifyTheme.Spacing.xxs)
            }
        }
        .frame(maxWidth: 340)
        .padding(.horizontal, TaskifyTheme.Spacing.lg)
    }
}
