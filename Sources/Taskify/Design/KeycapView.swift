import SwiftUI

/// Quiet monospaced keyboard shortcut pill calibrated for Warm Paper and Warm Obsidian surfaces.
struct KeycapView: View {
    let keys: String
    @Environment(\.colorScheme) private var colorScheme

    init(_ keys: String) {
        self.keys = keys
    }

    var body: some View {
        Text(keys)
            .font(TaskifyTheme.Typography.keycap)
            .foregroundStyle(TaskifyTheme.Colors.keycapText)
            .padding(.horizontal, 5.5)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.xSmall, style: .continuous)
                    .fill(TaskifyTheme.Colors.keycapFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.xSmall, style: .continuous)
                    .strokeBorder(TaskifyTheme.Colors.keycapBorder, lineWidth: 0.75)
            )
            .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.xSmall)
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.22 : 0.045),
                radius: 0.5,
                y: 0.75
            )
            .fixedSize()
            .accessibilityLabel("Shortcut \(keys)")
    }
}
