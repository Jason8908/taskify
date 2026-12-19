import SwiftUI

struct KeyboardShortcutsModal: View {
    @Environment(\.dismiss) private var dismiss

    private let onDismiss: (() -> Void)?

    @ViewState private var isCloseHovered = false
    @ViewState private var isDoneHovered = false

    init(onDismiss: (() -> Void)? = nil) {
        self.onDismiss = onDismiss
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.sheet, style: .continuous)
    }

    private var leftSections: [KeyboardShortcutSection] {
        KeyboardShortcutCatalog.sections.filter { $0.group == .navigation }
    }

    private var rightSections: [KeyboardShortcutSection] {
        KeyboardShortcutCatalog.sections.filter { $0.group != .navigation }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar

            TaskifyHairline()

            shortcutsBody

            TaskifyHairline()

            footerBar
        }
        .frame(width: TaskifyTheme.Layout.shortcutsModalWidth)
        .fixedSize(horizontal: false, vertical: true)
        .background(TaskifyTheme.Colors.elevatedSurface)
        .clipShape(cardShape)
        .overlay(
            cardShape
                .strokeBorder(TaskifyTheme.Colors.subtleBorder, lineWidth: 1)
                .allowsHitTesting(false)
        )
        .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.sheet)
        .taskifyFloatingShadow()
        .onExitCommand(perform: handleDismiss)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Keyboard Shortcuts")
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(TaskifyTheme.Colors.subtleFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 0.75)
                    )
                    .frame(width: 26, height: 26)

                Image(systemName: "keyboard")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TaskifyTheme.Colors.textSecondary)
            }
            .accessibilityHidden(true)

            Text("Keyboard Shortcuts")
                .font(TaskifyTheme.Typography.sheetInputTitle)
                .tracking(TaskifyTheme.Tracking.snug)
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)

            Spacer(minLength: TaskifyTheme.Spacing.sm)

            Button(action: handleDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(
                        isCloseHovered
                            ? TaskifyTheme.Colors.textPrimary
                            : TaskifyTheme.Colors.textTertiary
                    )
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                            .fill(isCloseHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isCloseHovered = hovering
                }
            }
            .help("Close (Esc)")
            .accessibilityLabel("Close Keyboard Shortcuts")
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }

    // MARK: - Shortcuts Grid

    private var shortcutsBody: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(leftSections) { section in
                    shortcutSectionView(section)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(.trailing, 20)

            TaskifyHairline(.vertical)

            VStack(alignment: .leading, spacing: 16) {
                ForEach(rightSections) { section in
                    shortcutSectionView(section)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(.leading, 20)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
    }

    private func shortcutSectionView(_ section: KeyboardShortcutSection) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(section.group.title.uppercased())
                .font(.system(size: 10.5, weight: .semibold, design: .default))
                .tracking(TaskifyTheme.Tracking.eyebrow)
                .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 5) {
                ForEach(section.items) { item in
                    shortcutRow(item)
                }
            }
        }
    }

    private func shortcutRow(_ item: KeyboardShortcutItem) -> some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .center, spacing: 6) {
                Text(item.title)
                    .font(TaskifyTheme.Typography.callout)
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                    .lineLimit(1)

                if let detail = item.detail, !detail.isEmpty {
                    scopeTag(detail)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 6)

            KeycapView(item.keycap)
        }
        .frame(minHeight: 22)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(shortcutAccessibilityLabel(for: item))
    }

    private func scopeTag(_ label: String) -> some View {
        let style = scopeTagStyle(for: label)

        return Text(label)
            .font(.system(size: 10, weight: .medium, design: .default))
            .foregroundStyle(style.foreground)
            .padding(.horizontal, 5.5)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.xSmall, style: .continuous)
                    .fill(style.background)
            )
            .lineLimit(1)
            .fixedSize()
    }

    private func scopeTagStyle(for label: String) -> (foreground: Color, background: Color) {
        switch label.lowercased() {
        case "notes":
            (TaskifyTheme.Colors.notes, TaskifyTheme.Colors.notesFill)
        case "calendar":
            (TaskifyTheme.Colors.calendar, TaskifyTheme.Colors.calendarFill)
        default:
            (TaskifyTheme.Colors.textTertiary, TaskifyTheme.Colors.subtleFill)
        }
    }

    private func shortcutAccessibilityLabel(for item: KeyboardShortcutItem) -> String {
        if let detail = item.detail, !detail.isEmpty {
            return "\(item.title), in \(detail), shortcut \(item.keycap)"
        }
        return "\(item.title), shortcut \(item.keycap)"
    }

    // MARK: - Footer

    private var footerBar: some View {
        HStack(spacing: TaskifyTheme.Spacing.sm) {
            HStack(spacing: 6) {
                KeycapView("⌘/")

                Text("Toggle anytime")
                    .font(TaskifyTheme.Typography.caption)
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
            }

            Spacer(minLength: TaskifyTheme.Spacing.sm)

            Button(action: handleDismiss) {
                HStack(spacing: 6) {
                    Text("Done")
                        .font(TaskifyTheme.Typography.callout.weight(.medium))
                        .foregroundStyle(
                            isDoneHovered
                                ? TaskifyTheme.Colors.textPrimary
                                : TaskifyTheme.Colors.textSecondary
                        )

                    KeycapView("Esc")
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isDoneHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isDoneHovered = hovering
                }
            }
            .accessibilityLabel("Done")
            .accessibilityHint("Shortcut Escape")
        }
        .padding(.leading, 22)
        .padding(.trailing, 13)
        .padding(.vertical, 11)
        .background(TaskifyTheme.Colors.inspector.opacity(0.55))
    }

    private func handleDismiss() {
        if let onDismiss {
            onDismiss()
        } else {
            dismiss()
        }
    }
}
