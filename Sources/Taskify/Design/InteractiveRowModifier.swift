import SwiftUI

struct InteractiveRowModifier: ViewModifier {
    let isSelected: Bool
    let cornerRadius: CGFloat
    @ViewState private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(backgroundColor)
            )
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isHovered = hovering
                }
            }
    }

    private var backgroundColor: Color {
        if isSelected {
            TaskifyTheme.Colors.selectedFill
        } else if isHovered {
            TaskifyTheme.Colors.hoverFill
        } else {
            .clear
        }
    }
}

extension View {
    func taskifyInteractiveRow(
        isSelected: Bool = false,
        cornerRadius: CGFloat = TaskifyTheme.Radius.medium
    ) -> some View {
        modifier(InteractiveRowModifier(isSelected: isSelected, cornerRadius: cornerRadius))
    }
}
