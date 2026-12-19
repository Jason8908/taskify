import AppKit
import SwiftUI

// SwiftUI's macOS 27 SDK shadows `@State` with an external macro whose plugin is absent in CLI CommandLineTools.
// Aliasing the underlying `@propertyWrapper struct SwiftUI.State` preserves identical runtime `DynamicProperty` semantics.
typealias ViewState<Value> = SwiftUI.State<Value>

/// Three-layer "Warm Paper & Precision Ink" design theme:
/// 1. `Palette` — raw sRGB Light ("Warm Paper") and Dark ("Warm Obsidian") swatches + deterministic adaptive resolver.
/// 2. `Colors`  — semantic surface, ink, brand accent, section accent, status, priority, and keycap tokens.
/// 3. Scales    — `Typography`, `Tracking`, `Elevation`, `Spacing`, `Radius`, `Layout`, `Animation`.
enum TaskifyTheme {

    // MARK: - Layer 1: Raw Palette

    enum Palette {
        struct Swatch: Equatable, Hashable, Sendable {
            let red: CGFloat
            let green: CGFloat
            let blue: CGFloat
            let alpha: CGFloat

            init(hex: UInt32, alpha: CGFloat = 1.0) {
                self.red = CGFloat((hex >> 16) & 0xFF) / 255.0
                self.green = CGFloat((hex >> 8) & 0xFF) / 255.0
                self.blue = CGFloat(hex & 0xFF) / 255.0
                self.alpha = alpha
            }

            init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat = 1.0) {
                self.red = red
                self.green = green
                self.blue = blue
                self.alpha = alpha
            }

            var nsColor: NSColor {
                NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
            }

            func withAlpha(_ alpha: CGFloat) -> Swatch {
                Swatch(red: red, green: green, blue: blue, alpha: alpha)
            }
        }

        // Warm Paper (Light) surfaces & inks
        static let paperOuterRail = Swatch(hex: 0xF3F1EC)
        static let paperCanvas = Swatch(hex: 0xFDFCFA)
        static let paperInspector = Swatch(hex: 0xF7F5F0)
        static let paperElevated = Swatch(hex: 0xFFFFFF)
        static let paperHover = Swatch(hex: 0xEFECE6)
        static let paperHairline = Swatch(hex: 0xE5E1D8)
        static let paperKeycapBorder = Swatch(hex: 0xDFDAD0)
        static let inkPrimary = Swatch(hex: 0x1C1B19)
        static let inkSecondary = Swatch(hex: 0x6E6A63)
        static let inkTertiary = Swatch(hex: 0x79746B)

        // Warm Obsidian (Dark) surfaces & inks
        static let obsidianOuterRail = Swatch(hex: 0x141416)
        static let obsidianCanvas = Swatch(hex: 0x1B1B1E)
        static let obsidianInspector = Swatch(hex: 0x17171A)
        static let obsidianElevated = Swatch(hex: 0x242428)
        static let obsidianHover = Swatch(hex: 0x252529)
        static let obsidianHairline = Swatch(red: 1, green: 1, blue: 1, alpha: 0.07)
        static let obsidianSubtleBorder = Swatch(red: 1, green: 1, blue: 1, alpha: 0.10)
        static let obsidianTopRim = Swatch(red: 1, green: 1, blue: 1, alpha: 0.06)
        static let obsidianKeycapBorder = Swatch(red: 1, green: 1, blue: 1, alpha: 0.11)
        static let obsidianInkPrimary = Swatch(hex: 0xF2F0EC)
        static let obsidianInkSecondary = Swatch(hex: 0x96928B)
        static let obsidianInkTertiary = Swatch(hex: 0x87837C)

        // Clear / utility
        static let clear = Swatch(red: 0, green: 0, blue: 0, alpha: 0)
        static let pureWhite = Swatch(hex: 0xFFFFFF)

        // Brand interactive accent — Warm Terracotta / Coral
        static let terracottaLight = Swatch(hex: 0xD95D39)
        static let terracottaHoverLight = Swatch(hex: 0xC8512E)
        static let terracottaDark = Swatch(hex: 0xE87452)
        static let terracottaHoverDark = Swatch(hex: 0xF08362)

        // Modal scrim
        static let obsidianScrim = Swatch(hex: 0x09090B, alpha: 0.54)

        // Rationed 5% semantic accents
        static let goldLight = Swatch(hex: 0xD99B26)
        static let goldTextLight = Swatch(hex: 0x9C6A0F)
        static let goldDark = Swatch(hex: 0xEBB44A)

        static let indigoLight = Swatch(hex: 0x5B6EE1)
        static let indigoDark = Swatch(hex: 0x8394F2)

        static let slateBlueLight = Swatch(hex: 0x3B7DDD)
        static let slateBlueDark = Swatch(hex: 0x67A1F2)

        static let sageLight = Swatch(hex: 0x4D8B6F)
        static let sageDark = Swatch(hex: 0x6EB090)

        static let coralRedLight = Swatch(hex: 0xD94B43)
        static let coralRedDark = Swatch(hex: 0xEF6E66)

        static let amberLight = Swatch(hex: 0xC47B1B)
        static let amberDark = Swatch(hex: 0xE59F45)

        /// Builds a deterministic adaptive `NSColor` that resolves in sRGB for `.aqua` and `.darkAqua`.
        static func adaptiveNSColor(light: Swatch, dark: Swatch) -> NSColor {
            NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                    ? dark.nsColor
                    : light.nsColor
            }
        }

        /// Resolves any adaptive `NSColor` to its exact sRGB `Swatch` under the given appearance name.
        static func resolve(_ color: NSColor, for appearanceName: NSAppearance.Name) -> Swatch {
            let appearance = NSAppearance(named: appearanceName)
            var resolved = NSColor.clear
            if let appearance {
                appearance.performAsCurrentDrawingAppearance {
                    resolved = color.usingColorSpace(.sRGB) ?? color
                }
            } else {
                resolved = color.usingColorSpace(.sRGB) ?? color
            }
            var r: CGFloat = 0
            var g: CGFloat = 0
            var b: CGFloat = 0
            var a: CGFloat = 0
            resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
            return Swatch(red: r, green: g, blue: b, alpha: a)
        }
    }

    // MARK: - Layer 2: Semantic Colors

    enum Colors {
        /// Underlying adaptive `NSColor` instances exposed for deterministic appearance testing and AppKit bridging.
        enum NS {
            // Surfaces
            static let outerRail = Palette.adaptiveNSColor(
                light: Palette.paperOuterRail,
                dark: Palette.obsidianOuterRail
            )
            static let canvas = Palette.adaptiveNSColor(
                light: Palette.paperCanvas,
                dark: Palette.obsidianCanvas
            )
            static let inspector = Palette.adaptiveNSColor(
                light: Palette.paperInspector,
                dark: Palette.obsidianInspector
            )
            static let surface = inspector
            static let elevatedSurface = Palette.adaptiveNSColor(
                light: Palette.paperElevated,
                dark: Palette.obsidianElevated
            )
            static let subtleFill = Palette.adaptiveNSColor(
                light: Palette.inkPrimary.withAlpha(0.045),
                dark: Palette.obsidianInkPrimary.withAlpha(0.055)
            )
            static let neutralFill = Palette.adaptiveNSColor(
                light: Palette.inkPrimary.withAlpha(0.09),
                dark: Palette.obsidianInkPrimary.withAlpha(0.11)
            )
            static let hoverFill = Palette.adaptiveNSColor(
                light: Palette.paperHover,
                dark: Palette.obsidianHover
            )
            static let selectedFill = Palette.adaptiveNSColor(
                light: Palette.terracottaLight.withAlpha(0.10),
                dark: Palette.terracottaDark.withAlpha(0.11)
            )
            static let hairline = Palette.adaptiveNSColor(
                light: Palette.paperHairline,
                dark: Palette.obsidianHairline
            )
            static let subtleBorder = Palette.adaptiveNSColor(
                light: Palette.paperHairline,
                dark: Palette.obsidianSubtleBorder
            )
            static let topRim = Palette.adaptiveNSColor(
                light: Palette.clear,
                dark: Palette.obsidianTopRim
            )

            // Inks
            static let textPrimary = Palette.adaptiveNSColor(
                light: Palette.inkPrimary,
                dark: Palette.obsidianInkPrimary
            )
            static let textSecondary = Palette.adaptiveNSColor(
                light: Palette.inkSecondary,
                dark: Palette.obsidianInkSecondary
            )
            static let textTertiary = Palette.adaptiveNSColor(
                light: Palette.inkTertiary,
                dark: Palette.obsidianInkTertiary
            )

            // Brand interactive accent
            static let accent = Palette.adaptiveNSColor(
                light: Palette.terracottaLight,
                dark: Palette.terracottaDark
            )
            static let accentHover = Palette.adaptiveNSColor(
                light: Palette.terracottaHoverLight,
                dark: Palette.terracottaHoverDark
            )
            static let accentButtonText = Palette.adaptiveNSColor(
                light: Palette.pureWhite,
                dark: Palette.obsidianOuterRail
            )
            static let accentFill = Palette.adaptiveNSColor(
                light: Palette.terracottaLight.withAlpha(0.11),
                dark: Palette.terracottaDark.withAlpha(0.14)
            )
            static let accentHoverFill = Palette.adaptiveNSColor(
                light: Palette.terracottaLight.withAlpha(0.17),
                dark: Palette.terracottaDark.withAlpha(0.20)
            )
            static let accentBorder = Palette.adaptiveNSColor(
                light: Palette.terracottaLight.withAlpha(0.26),
                dark: Palette.terracottaDark.withAlpha(0.32)
            )

            // Overlay & progress surfaces
            static let modalScrim = Palette.adaptiveNSColor(
                light: Palette.inkPrimary.withAlpha(0.18),
                dark: Palette.obsidianScrim
            )
            static let progressTrack = Palette.adaptiveNSColor(
                light: Palette.inkPrimary.withAlpha(0.075),
                dark: Palette.obsidianInkPrimary.withAlpha(0.09)
            )

            // Rationed section accents
            static let today = Palette.adaptiveNSColor(
                light: Palette.goldLight,
                dark: Palette.goldDark
            )
            static let todayText = Palette.adaptiveNSColor(
                light: Palette.goldTextLight,
                dark: Palette.goldDark
            )
            static let todayFill = Palette.adaptiveNSColor(
                light: Palette.goldLight.withAlpha(0.13),
                dark: Palette.goldDark.withAlpha(0.15)
            )

            static let calendar = Palette.adaptiveNSColor(
                light: Palette.indigoLight,
                dark: Palette.indigoDark
            )
            static let calendarFill = Palette.adaptiveNSColor(
                light: Palette.indigoLight.withAlpha(0.11),
                dark: Palette.indigoDark.withAlpha(0.15)
            )
            static let calendarBorder = Palette.adaptiveNSColor(
                light: Palette.indigoLight.withAlpha(0.28),
                dark: Palette.indigoDark.withAlpha(0.36)
            )

            static let tasks = Palette.adaptiveNSColor(
                light: Palette.slateBlueLight,
                dark: Palette.slateBlueDark
            )
            static let tasksFill = Palette.adaptiveNSColor(
                light: Palette.slateBlueLight.withAlpha(0.11),
                dark: Palette.slateBlueDark.withAlpha(0.15)
            )

            static let notes = Palette.adaptiveNSColor(
                light: Palette.sageLight,
                dark: Palette.sageDark
            )
            static let notesFill = Palette.adaptiveNSColor(
                light: Palette.sageLight.withAlpha(0.12),
                dark: Palette.sageDark.withAlpha(0.15)
            )
            static let notesHoverFill = Palette.adaptiveNSColor(
                light: Palette.sageLight.withAlpha(0.18),
                dark: Palette.sageDark.withAlpha(0.22)
            )
            static let notesBorder = Palette.adaptiveNSColor(
                light: Palette.sageLight.withAlpha(0.28),
                dark: Palette.sageDark.withAlpha(0.34)
            )

            // Urgency & statuses
            static let overdue = Palette.adaptiveNSColor(
                light: Palette.coralRedLight,
                dark: Palette.coralRedDark
            )
            static let overdueFill = Palette.adaptiveNSColor(
                light: Palette.coralRedLight.withAlpha(0.11),
                dark: Palette.coralRedDark.withAlpha(0.15)
            )

            static let inProgress = tasks
            static let inProgressFill = tasksFill

            static let done = notes
            static let doneFill = notesFill
            static let doneCheckmark = Palette.adaptiveNSColor(
                light: Palette.pureWhite,
                dark: Palette.obsidianOuterRail
            )

            // Priorities
            static let priorityLow = Palette.adaptiveNSColor(
                light: Palette.inkSecondary,
                dark: Palette.obsidianInkSecondary
            )
            static let priorityLowFill = Palette.adaptiveNSColor(
                light: Palette.inkSecondary.withAlpha(0.10),
                dark: Palette.obsidianInkSecondary.withAlpha(0.14)
            )

            static let priorityMedium = Palette.adaptiveNSColor(
                light: Palette.amberLight,
                dark: Palette.amberDark
            )
            static let priorityMediumFill = Palette.adaptiveNSColor(
                light: Palette.amberLight.withAlpha(0.12),
                dark: Palette.amberDark.withAlpha(0.15)
            )

            static let priorityHigh = overdue
            static let priorityHighFill = overdueFill

            // Keycap controls
            static let keycapFill = Palette.adaptiveNSColor(
                light: Palette.inkPrimary.withAlpha(0.045),
                dark: Palette.pureWhite.withAlpha(0.065)
            )
            static let keycapBorder = Palette.adaptiveNSColor(
                light: Palette.paperKeycapBorder,
                dark: Palette.obsidianKeycapBorder
            )
            static let keycapText = textSecondary
        }

        // Surfaces
        static let outerRail = Color(nsColor: NS.outerRail)
        static let canvas = Color(nsColor: NS.canvas)
        static let inspector = Color(nsColor: NS.inspector)
        static let surface = Color(nsColor: NS.surface)
        static let elevatedSurface = Color(nsColor: NS.elevatedSurface)
        static let subtleFill = Color(nsColor: NS.subtleFill)
        static let neutralFill = Color(nsColor: NS.neutralFill)
        static let hoverFill = Color(nsColor: NS.hoverFill)
        static let selectedFill = Color(nsColor: NS.selectedFill)
        static let hairline = Color(nsColor: NS.hairline)
        static let subtleBorder = Color(nsColor: NS.subtleBorder)
        static let topRim = Color(nsColor: NS.topRim)

        // Inks
        static let textPrimary = Color(nsColor: NS.textPrimary)
        static let textSecondary = Color(nsColor: NS.textSecondary)
        static let textTertiary = Color(nsColor: NS.textTertiary)

        // Brand interactive accent
        static let accent = Color(nsColor: NS.accent)
        static let accentHover = Color(nsColor: NS.accentHover)
        static let accentButtonText = Color(nsColor: NS.accentButtonText)
        static let accentFill = Color(nsColor: NS.accentFill)
        static let accentHoverFill = Color(nsColor: NS.accentHoverFill)
        static let accentBorder = Color(nsColor: NS.accentBorder)

        // Overlay & progress surfaces
        static let modalScrim = Color(nsColor: NS.modalScrim)
        static let progressTrack = Color(nsColor: NS.progressTrack)

        // Rationed section accents
        static let today = Color(nsColor: NS.today)
        static let todayText = Color(nsColor: NS.todayText)
        static let todayFill = Color(nsColor: NS.todayFill)

        static let calendar = Color(nsColor: NS.calendar)
        static let calendarFill = Color(nsColor: NS.calendarFill)
        static let calendarBorder = Color(nsColor: NS.calendarBorder)

        static let tasks = Color(nsColor: NS.tasks)
        static let tasksFill = Color(nsColor: NS.tasksFill)

        static let notes = Color(nsColor: NS.notes)
        static let notesFill = Color(nsColor: NS.notesFill)
        static let notesHoverFill = Color(nsColor: NS.notesHoverFill)
        static let notesBorder = Color(nsColor: NS.notesBorder)

        // Urgency & statuses
        static let overdue = Color(nsColor: NS.overdue)
        static let overdueFill = Color(nsColor: NS.overdueFill)

        static let inProgress = Color(nsColor: NS.inProgress)
        static let inProgressFill = Color(nsColor: NS.inProgressFill)

        static let done = Color(nsColor: NS.done)
        static let doneFill = Color(nsColor: NS.doneFill)
        static let doneCheckmark = Color(nsColor: NS.doneCheckmark)

        // Priorities
        static let priorityLow = Color(nsColor: NS.priorityLow)
        static let priorityLowFill = Color(nsColor: NS.priorityLowFill)

        static let priorityMedium = Color(nsColor: NS.priorityMedium)
        static let priorityMediumFill = Color(nsColor: NS.priorityMediumFill)

        static let priorityHigh = Color(nsColor: NS.priorityHigh)
        static let priorityHighFill = Color(nsColor: NS.priorityHighFill)

        // Keycap controls
        static let keycapFill = Color(nsColor: NS.keycapFill)
        static let keycapBorder = Color(nsColor: NS.keycapBorder)
        static let keycapText = Color(nsColor: NS.keycapText)
    }

    // MARK: - Layer 3: Scales

    enum Typography {
        // SF Pro UI hierarchy
        static let pageTitle = Font.system(size: 24, weight: .semibold, design: .default)
        static let sectionTitle = Font.system(size: 15, weight: .semibold, design: .default)
        static let sheetInputTitle = Font.system(size: 17, weight: .medium, design: .default)
        static let rowTitle = Font.system(size: 13.5, weight: .regular, design: .default)
        static let body = Font.system(size: 13.5, weight: .regular, design: .default)
        static let callout = Font.system(size: 12.5, weight: .regular, design: .default)
        static let caption = Font.system(size: 11.5, weight: .regular, design: .default)

        // Editorial New York Serif hierarchy (Notes & stationery surfaces)
        static let noteTitle = Font.system(size: 26, weight: .semibold, design: .serif)
        static let editorialTitle = Font.system(size: 21, weight: .semibold, design: .serif)
        static let noteRowTitle = Font.system(size: 14, weight: .medium, design: .serif)
        static let noteBodyFontSize: CGFloat = 14.5
        static let noteBodyLineHeightMultiplier: CGFloat = 1.55
        static let noteBodyLineSpacing: CGFloat = 5.5
        static let noteBody = Font.system(size: noteBodyFontSize, weight: .regular, design: .default)

        // Precision monospaced & tabular numerals
        static let numericCaption = Font.system(size: 11.5, weight: .medium, design: .default).monospacedDigit()
        static let sidebarBadge = Font.system(size: 11.5, weight: .medium, design: .monospaced).monospacedDigit()
        static let monoMeta = Font.system(size: 11, weight: .regular, design: .monospaced).monospacedDigit()
        static let keycap = Font.system(size: 10.5, weight: .medium, design: .monospaced).monospacedDigit()
    }

    enum Tracking {
        static let tight: CGFloat = -0.45
        static let snug: CGFloat = -0.20
        static let editorial: CGFloat = -0.30
        static let normal: CGFloat = 0
        static let eyebrow: CGFloat = 0.55
    }

    enum Elevation {
        struct ShadowLayer: Equatable, Hashable, Sendable {
            let lightOpacity: Double
            let darkOpacity: Double
            let radius: CGFloat
            let y: CGFloat

            func color(for colorScheme: ColorScheme) -> Color {
                Color.black.opacity(colorScheme == .dark ? darkOpacity : lightOpacity)
            }
        }

        static let subtle = ShadowLayer(
            lightOpacity: 0.06,
            darkOpacity: 0.28,
            radius: 2,
            y: 1
        )

        static let floatingContact = ShadowLayer(
            lightOpacity: 0.05,
            darkOpacity: 0.30,
            radius: 4,
            y: 1.5
        )

        static let floatingAmbient = ShadowLayer(
            lightOpacity: 0.09,
            darkOpacity: 0.46,
            radius: 24,
            y: 12
        )
    }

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
        static let xSmall: CGFloat = 4.5
        static let small: CGFloat = 6
        static let medium: CGFloat = 8
        static let large: CGFloat = 12
        static let sheet: CGFloat = 14
    }

    enum Layout {
        static let sidebarMinWidth: CGFloat = 190
        static let sidebarIdealWidth: CGFloat = 220
        static let sidebarMaxWidth: CGFloat = 260
        static let sidebarRailWidth: CGFloat = 216
        static let sidebarTrafficLightClearance: CGFloat = 38
        static let collapsedChromeHeight: CGFloat = 38
        static let collapsedExpandButtonLeading: CGFloat = 78
        static let workspaceCanvasInset: CGFloat = 8
        static let windowMinWidth: CGFloat = 800
        static let windowMinHeight: CGFloat = 500
        static let defaultWindowWidth: CGFloat = 1240
        static let defaultWindowHeight: CGFloat = 740
        static let contentMaxWidth: CGFloat = 760
        static let contentHorizontalPadding: CGFloat = 32
        static let contentVerticalPadding: CGFloat = 24
        static let noteListColumnWidth: CGFloat = 272
        static let calendarAgendaWidth: CGFloat = 272
        static let calendarSideBySideMinWidth: CGFloat = 880
        static let noteReadableMeasure: CGFloat = 640
        static let noteEditorHorizontalPadding: CGFloat = 36
        static let noteEditorVerticalPadding: CGFloat = 28
        static let quickAddWidth: CGFloat = 540
        static let shortcutsModalWidth: CGFloat = 580
    }

    enum Animation {
        static let quick = SwiftUI.Animation.easeOut(duration: 0.14)
        static let smooth = SwiftUI.Animation.spring(response: 0.24, dampingFraction: 0.88)
        static let checkbox = SwiftUI.Animation.spring(response: 0.28, dampingFraction: 0.68)
        static let modal = SwiftUI.Animation.spring(response: 0.26, dampingFraction: 0.86)
    }
}

// MARK: - Surface & Divider Primitives

struct TaskifyHairline: View {
    let axis: Axis

    init(_ axis: Axis = .horizontal) {
        self.axis = axis
    }

    var body: some View {
        Rectangle()
            .fill(TaskifyTheme.Colors.hairline)
            .frame(
                width: axis == .vertical ? 1 : nil,
                height: axis == .horizontal ? 1 : nil
            )
    }
}

private struct TaskifyTopRimModifier: ViewModifier {
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: TaskifyTheme.Colors.topRim, location: 0.0),
                                .init(color: TaskifyTheme.Colors.topRim, location: 0.06),
                                .init(color: .clear, location: 0.30),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
            )
    }
}

private struct TaskifyFloatingShadowModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let contact = TaskifyTheme.Elevation.floatingContact
        let ambient = TaskifyTheme.Elevation.floatingAmbient

        content
            .shadow(
                color: contact.color(for: colorScheme),
                radius: contact.radius,
                y: contact.y
            )
            .shadow(
                color: ambient.color(for: colorScheme),
                radius: ambient.radius,
                y: ambient.y
            )
    }
}

extension View {
    /// Adds a subtle 1px top rim highlight on Warm Obsidian dark surfaces (clear in Light mode).
    func taskifyTopRim(cornerRadius: CGFloat = TaskifyTheme.Radius.large) -> some View {
        modifier(TaskifyTopRimModifier(cornerRadius: cornerRadius))
    }

    /// Applies the calibrated dual-layer floating shadow for elevated modals and cards.
    func taskifyFloatingShadow() -> some View {
        modifier(TaskifyFloatingShadowModifier())
    }
}

// MARK: - Modal Presentation Environment

private struct TaskifyModalPresentedKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    var taskifyModalPresented: Bool {
        get { self[TaskifyModalPresentedKey.self] }
        set { self[TaskifyModalPresentedKey.self] = newValue }
    }
}
