import AppKit
import SwiftUI

// SwiftUI's macOS 27 SDK shadows `@State` with an external macro whose plugin is absent in CLI CommandLineTools.
// Aliasing the underlying `@propertyWrapper struct SwiftUI.State` preserves identical runtime `DynamicProperty` semantics.
typealias ViewState<Value> = SwiftUI.State<Value>

enum TaskifyTheme {
    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    enum Radius {
        static let small: CGFloat = 6
        static let medium: CGFloat = 8
        static let large: CGFloat = 12
    }

    enum Layout {
        static let sidebarMinWidth: CGFloat = 190
        static let sidebarIdealWidth: CGFloat = 220
        static let sidebarMaxWidth: CGFloat = 260
        static let windowMinWidth: CGFloat = 820
        static let windowMinHeight: CGFloat = 540
        static let defaultWindowWidth: CGFloat = 1040
        static let defaultWindowHeight: CGFloat = 680
        static let contentMaxWidth: CGFloat = 760
        static let contentHorizontalPadding: CGFloat = 32
        static let contentVerticalPadding: CGFloat = 24
        static let quickAddWidth: CGFloat = 480
    }

    enum Colors {
        static let canvas = Color(nsColor: .windowBackgroundColor)
        static let surface = Color(nsColor: .controlBackgroundColor)
        static let subtleFill = Color.primary.opacity(0.045)
        static let hoverFill = Color.primary.opacity(0.055)
        static let selectedFill = Color.accentColor.opacity(0.13)
        static let hairline = Color(nsColor: .separatorColor).opacity(0.6)
        static let subtleBorder = Color.primary.opacity(0.09)

        static let textPrimary = Color.primary
        static let textSecondary = Color.secondary
        static let textTertiary = Color(nsColor: .tertiaryLabelColor)

        static let overdue = Color(nsColor: .systemRed)
        static let overdueFill = Color(nsColor: .systemRed).opacity(0.11)

        static let today = Color.accentColor
        static let todayFill = Color.accentColor.opacity(0.11)

        static let inProgress = Color(nsColor: .systemBlue)
        static let inProgressFill = Color(nsColor: .systemBlue).opacity(0.11)

        static let done = Color(nsColor: .systemGreen)
        static let doneFill = Color(nsColor: .systemGreen).opacity(0.11)

        static let priorityLow = Color(nsColor: .secondaryLabelColor)
        static let priorityMedium = Color(nsColor: .systemOrange)
        static let priorityMediumFill = Color(nsColor: .systemOrange).opacity(0.11)
        static let priorityHigh = Color(nsColor: .systemRed)
        static let priorityHighFill = Color(nsColor: .systemRed).opacity(0.11)
    }

    enum Typography {
        static let pageTitle = Font.title.weight(.semibold)
        static let sectionTitle = Font.title3.weight(.semibold)
        static let sheetInputTitle = Font.title3.weight(.medium)
        static let body = Font.body
        static let callout = Font.callout
        static let caption = Font.subheadline
        static let numericCaption = Font.subheadline.weight(.medium).monospacedDigit()
        static let sidebarBadge = Font.callout.weight(.medium).monospacedDigit()
    }

    enum Animation {
        static let quick = SwiftUI.Animation.easeOut(duration: 0.14)
        static let smooth = SwiftUI.Animation.spring(response: 0.24, dampingFraction: 0.88)
    }
}

struct TaskifyHairline: View {
    var body: some View {
        Rectangle()
            .fill(TaskifyTheme.Colors.hairline)
            .frame(height: 1)
    }
}
