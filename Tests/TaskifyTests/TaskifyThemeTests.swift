import AppKit
import Foundation
import SwiftUI
import Testing
@testable import Taskify

@Suite("TaskifyTheme")
struct TaskifyThemeTests {
    @Test("surface tokens resolve to Warm Paper and Warm Obsidian swatches")
    func surfaceColors() {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let isDark = appearance == .darkAqua
            expectColor(TaskifyTheme.Colors.NS.outerRail, hex: isDark ? 0x141416 : 0xF3F1EC, for: appearance)
            expectColor(TaskifyTheme.Colors.NS.canvas, hex: isDark ? 0x1B1B1E : 0xFDFCFA, for: appearance)
            expectColor(TaskifyTheme.Colors.NS.inspector, hex: isDark ? 0x17171A : 0xF7F5F0, for: appearance)
            expectColor(TaskifyTheme.Colors.NS.surface, hex: isDark ? 0x17171A : 0xF7F5F0, for: appearance)
            expectColor(TaskifyTheme.Colors.NS.hoverFill, hex: isDark ? 0x252529 : 0xEFECE6, for: appearance)
            expectColor(
                TaskifyTheme.Colors.NS.hairline,
                hex: isDark ? 0xFFFFFF : 0xE5E1D8,
                alpha: isDark ? 0.07 : 1,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.topRim,
                hex: isDark ? 0xFFFFFF : 0x000000,
                alpha: isDark ? 0.06 : 0,
                for: appearance
            )
            expectEquivalent(
                TaskifyTheme.Palette.resolve(TaskifyTheme.Colors.NS.inspector, for: appearance),
                TaskifyTheme.Palette.resolve(TaskifyTheme.Colors.NS.surface, for: appearance)
            )
        }
    }

    @Test("ink tiers resolve accurately and meet WCAG AA contrast")
    func inkColorsAndContrast() {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let isDark = appearance == .darkAqua
            let canvas = TaskifyTheme.Palette.resolve(TaskifyTheme.Colors.NS.canvas, for: appearance)
            let inkExpectations: [(NSColor, UInt32)] = [
                (TaskifyTheme.Colors.NS.textPrimary, isDark ? 0xF2F0EC : 0x1C1B19),
                (TaskifyTheme.Colors.NS.textSecondary, isDark ? 0x96928B : 0x6E6A63),
                (TaskifyTheme.Colors.NS.textTertiary, isDark ? 0x87837C : 0x79746B),
            ]

            for (ink, hex) in inkExpectations {
                expectColor(ink, hex: hex, for: appearance)
                let resolvedInk = TaskifyTheme.Palette.resolve(ink, for: appearance)
                #expect(contrastRatio(resolvedInk, on: canvas) >= 4.5)
            }
        }

        expectColor(TaskifyTheme.Colors.NS.todayText, hex: 0x9C6A0F, for: .aqua)
        expectColor(TaskifyTheme.Colors.NS.todayText, hex: 0xEBB44A, for: .darkAqua)
        let lightCanvas = TaskifyTheme.Palette.resolve(TaskifyTheme.Colors.NS.canvas, for: .aqua)
        let lightTodayText = TaskifyTheme.Palette.resolve(TaskifyTheme.Colors.NS.todayText, for: .aqua)
        #expect(contrastRatio(lightTodayText, on: lightCanvas) >= 4.5)

        expectColor(TaskifyTheme.Colors.NS.doneCheckmark, hex: 0x141416, for: .darkAqua)
        let darkDone = TaskifyTheme.Palette.resolve(TaskifyTheme.Colors.NS.done, for: .darkAqua)
        let darkDoneCheckmark = TaskifyTheme.Palette.resolve(TaskifyTheme.Colors.NS.doneCheckmark, for: .darkAqua)
        #expect(contrastRatio(darkDoneCheckmark, on: darkDone) >= 4.5)
    }

    @Test("Terracotta accent and washes retain their mode-specific colors and alpha")
    func brandAccentColors() {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let isDark = appearance == .darkAqua
            let accentHex: UInt32 = isDark ? 0xE87452 : 0xD95D39
            expectColor(TaskifyTheme.Colors.NS.accent, hex: accentHex, for: appearance)
            expectColor(
                TaskifyTheme.Colors.NS.accentFill,
                hex: accentHex,
                alpha: isDark ? 0.14 : 0.11,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.selectedFill,
                hex: accentHex,
                alpha: isDark ? 0.11 : 0.10,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.accentBorder,
                hex: accentHex,
                alpha: isDark ? 0.32 : 0.26,
                for: appearance
            )
        }
    }

    @Test("section and urgency accents resolve to their semantic swatches")
    func semanticAccentColors() {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let isDark = appearance == .darkAqua
            expectColor(TaskifyTheme.Colors.NS.today, hex: isDark ? 0xEBB44A : 0xD99B26, for: appearance)
            expectColor(TaskifyTheme.Colors.NS.calendar, hex: isDark ? 0x8394F2 : 0x5B6EE1, for: appearance)
            expectColor(TaskifyTheme.Colors.NS.tasks, hex: isDark ? 0x67A1F2 : 0x3B7DDD, for: appearance)
            expectColor(TaskifyTheme.Colors.NS.notes, hex: isDark ? 0x6EB090 : 0x4D8B6F, for: appearance)
            expectColor(TaskifyTheme.Colors.NS.overdue, hex: isDark ? 0xEF6E66 : 0xD94B43, for: appearance)
            expectColor(
                TaskifyTheme.Colors.NS.todayFill,
                hex: isDark ? 0xEBB44A : 0xD99B26,
                alpha: isDark ? 0.15 : 0.13,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.calendarFill,
                hex: isDark ? 0x8394F2 : 0x5B6EE1,
                alpha: isDark ? 0.15 : 0.11,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.calendarBorder,
                hex: isDark ? 0x8394F2 : 0x5B6EE1,
                alpha: isDark ? 0.36 : 0.28,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.tasksFill,
                hex: isDark ? 0x67A1F2 : 0x3B7DDD,
                alpha: isDark ? 0.15 : 0.11,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.notesFill,
                hex: isDark ? 0x6EB090 : 0x4D8B6F,
                alpha: isDark ? 0.15 : 0.12,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.notesHoverFill,
                hex: isDark ? 0x6EB090 : 0x4D8B6F,
                alpha: isDark ? 0.22 : 0.18,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.notesBorder,
                hex: isDark ? 0x6EB090 : 0x4D8B6F,
                alpha: isDark ? 0.34 : 0.28,
                for: appearance
            )
            expectColor(
                TaskifyTheme.Colors.NS.overdueFill,
                hex: isDark ? 0xEF6E66 : 0xD94B43,
                alpha: isDark ? 0.15 : 0.11,
                for: appearance
            )
        }
    }

    @Test("AppSection colors and fills bridge to their semantic tokens in both appearances")
    func appSectionColorsAndFills() {
        let tokens: [(AppSection, NSColor, NSColor)] = [
            (.today, TaskifyTheme.Colors.NS.today, TaskifyTheme.Colors.NS.todayFill),
            (.calendar, TaskifyTheme.Colors.NS.calendar, TaskifyTheme.Colors.NS.calendarFill),
            (.tasks, TaskifyTheme.Colors.NS.tasks, TaskifyTheme.Colors.NS.tasksFill),
            (.notes, TaskifyTheme.Colors.NS.notes, TaskifyTheme.Colors.NS.notesFill),
        ]

        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let sectionSwatches = tokens.map { section, _, _ in
                TaskifyTheme.Palette.resolve(NSColor(section.accentColor), for: appearance)
            }
            #expect(Set(sectionSwatches).count == AppSection.allCases.count)

            for (section, colorToken, fillToken) in tokens {
                let sectionColor = TaskifyTheme.Palette.resolve(NSColor(section.accentColor), for: appearance)
                let sectionFill = TaskifyTheme.Palette.resolve(NSColor(section.accentFill), for: appearance)
                expectEquivalent(sectionColor, TaskifyTheme.Palette.resolve(colorToken, for: appearance))
                expectEquivalent(sectionFill, TaskifyTheme.Palette.resolve(fillToken, for: appearance))
            }
        }
    }

    @Test("SwiftUI semantic colors bridge one-to-one to their adaptive AppKit tokens")
    func swiftUIColorBridges() {
        let tokenPairs: [(Color, NSColor)] = [
            (TaskifyTheme.Colors.outerRail, TaskifyTheme.Colors.NS.outerRail),
            (TaskifyTheme.Colors.canvas, TaskifyTheme.Colors.NS.canvas),
            (TaskifyTheme.Colors.inspector, TaskifyTheme.Colors.NS.inspector),
            (TaskifyTheme.Colors.surface, TaskifyTheme.Colors.NS.surface),
            (TaskifyTheme.Colors.hoverFill, TaskifyTheme.Colors.NS.hoverFill),
            (TaskifyTheme.Colors.hairline, TaskifyTheme.Colors.NS.hairline),
            (TaskifyTheme.Colors.topRim, TaskifyTheme.Colors.NS.topRim),
            (TaskifyTheme.Colors.textPrimary, TaskifyTheme.Colors.NS.textPrimary),
            (TaskifyTheme.Colors.textSecondary, TaskifyTheme.Colors.NS.textSecondary),
            (TaskifyTheme.Colors.textTertiary, TaskifyTheme.Colors.NS.textTertiary),
            (TaskifyTheme.Colors.accent, TaskifyTheme.Colors.NS.accent),
            (TaskifyTheme.Colors.accentFill, TaskifyTheme.Colors.NS.accentFill),
            (TaskifyTheme.Colors.selectedFill, TaskifyTheme.Colors.NS.selectedFill),
            (TaskifyTheme.Colors.accentBorder, TaskifyTheme.Colors.NS.accentBorder),
            (TaskifyTheme.Colors.today, TaskifyTheme.Colors.NS.today),
            (TaskifyTheme.Colors.todayText, TaskifyTheme.Colors.NS.todayText),
            (TaskifyTheme.Colors.calendar, TaskifyTheme.Colors.NS.calendar),
            (TaskifyTheme.Colors.calendarBorder, TaskifyTheme.Colors.NS.calendarBorder),
            (TaskifyTheme.Colors.tasks, TaskifyTheme.Colors.NS.tasks),
            (TaskifyTheme.Colors.notes, TaskifyTheme.Colors.NS.notes),
            (TaskifyTheme.Colors.notesHoverFill, TaskifyTheme.Colors.NS.notesHoverFill),
            (TaskifyTheme.Colors.notesBorder, TaskifyTheme.Colors.NS.notesBorder),
            (TaskifyTheme.Colors.overdue, TaskifyTheme.Colors.NS.overdue),
            (TaskifyTheme.Colors.done, TaskifyTheme.Colors.NS.done),
            (TaskifyTheme.Colors.doneCheckmark, TaskifyTheme.Colors.NS.doneCheckmark),
        ]

        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for (color, appKitToken) in tokenPairs {
                expectEquivalent(
                    TaskifyTheme.Palette.resolve(NSColor(color), for: appearance),
                    TaskifyTheme.Palette.resolve(appKitToken, for: appearance)
                )
            }
        }
    }

    @Test("section chip tones use accessible Today text and each section accent")
    func sectionChipTones() {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for section in AppSection.allCases {
                let tone = TaskifyChipTone.forSection(section)
                let expectedForeground = section == .today ? TaskifyTheme.Colors.todayText : section.accentColor
                expectEquivalent(
                    TaskifyTheme.Palette.resolve(NSColor(tone.foreground), for: appearance),
                    TaskifyTheme.Palette.resolve(NSColor(expectedForeground), for: appearance)
                )
                expectEquivalent(
                    TaskifyTheme.Palette.resolve(NSColor(tone.background), for: appearance),
                    TaskifyTheme.Palette.resolve(NSColor(section.accentFill), for: appearance)
                )
            }
        }
    }

    @Test("typography, spacing, radius, layout, tracking, and elevation tokens stay coherent")
    func designScaleTokens() {
        let interfaceFonts = [
            TaskifyTheme.Typography.pageTitle,
            TaskifyTheme.Typography.sectionTitle,
            TaskifyTheme.Typography.sheetInputTitle,
            TaskifyTheme.Typography.rowTitle,
            TaskifyTheme.Typography.body,
            TaskifyTheme.Typography.callout,
            TaskifyTheme.Typography.caption,
        ]
        let editorialFonts = [
            TaskifyTheme.Typography.noteTitle,
            TaskifyTheme.Typography.editorialTitle,
            TaskifyTheme.Typography.noteRowTitle,
            TaskifyTheme.Typography.noteBody,
        ]
        let precisionFonts = [
            TaskifyTheme.Typography.numericCaption,
            TaskifyTheme.Typography.sidebarBadge,
            TaskifyTheme.Typography.monoMeta,
            TaskifyTheme.Typography.keycap,
        ]
        #expect(interfaceFonts.count == 7)
        #expect(editorialFonts.count == 4)
        #expect(precisionFonts.count == 4)
        #expect(TaskifyTheme.Typography.noteBodyFontSize == 14.5)
        #expect(TaskifyTheme.Typography.noteBodyLineHeightMultiplier == 1.55)
        #expect(TaskifyTheme.Typography.noteBodyLineSpacing > 0)

        let spacing = [
            TaskifyTheme.Spacing.xxs,
            TaskifyTheme.Spacing.xs,
            TaskifyTheme.Spacing.sm,
            TaskifyTheme.Spacing.md,
            TaskifyTheme.Spacing.lg,
            TaskifyTheme.Spacing.xl,
            TaskifyTheme.Spacing.xxl,
        ]
        #expect(zip(spacing, spacing.dropFirst()).allSatisfy { $0 < $1 })

        let radii = [
            TaskifyTheme.Radius.xSmall,
            TaskifyTheme.Radius.small,
            TaskifyTheme.Radius.medium,
            TaskifyTheme.Radius.large,
            TaskifyTheme.Radius.sheet,
        ]
        #expect(zip(radii, radii.dropFirst()).allSatisfy { $0 < $1 })

        #expect(TaskifyTheme.Layout.sidebarMinWidth < TaskifyTheme.Layout.sidebarIdealWidth)
        #expect(TaskifyTheme.Layout.sidebarIdealWidth < TaskifyTheme.Layout.sidebarMaxWidth)
        #expect(TaskifyTheme.Layout.windowMinWidth == 800)
        #expect(TaskifyTheme.Layout.windowMinHeight == 500)
        #expect(TaskifyTheme.Layout.defaultWindowWidth == 1240)
        #expect(TaskifyTheme.Layout.defaultWindowHeight == 740)
        #expect(TaskifyTheme.Layout.windowMinWidth < TaskifyTheme.Layout.defaultWindowWidth)
        #expect(TaskifyTheme.Layout.windowMinHeight < TaskifyTheme.Layout.defaultWindowHeight)
        #expect(TaskifyTheme.Layout.shortcutsModalWidth == 580)
        #expect(TaskifyTheme.Layout.shortcutsModalWidth < TaskifyTheme.Layout.windowMinWidth)
        #expect(TaskifyTheme.Layout.noteReadableMeasure == 640)
        #expect(TaskifyTheme.Layout.noteReadableMeasure < TaskifyTheme.Layout.contentMaxWidth)
        #expect(TaskifyTheme.Layout.noteListColumnWidth > 0)
        #expect(TaskifyTheme.Layout.noteListColumnWidth == 272)
        #expect(TaskifyTheme.Layout.calendarAgendaWidth == 272)
        #expect(TaskifyTheme.Layout.calendarSideBySideMinWidth == 880)
        #expect(TaskifyTheme.Layout.noteEditorHorizontalPadding == 36)
        #expect(TaskifyTheme.Layout.noteEditorVerticalPadding == 28)
        #expect(TaskifyTheme.Tracking.tight < TaskifyTheme.Tracking.snug)
        #expect(TaskifyTheme.Tracking.snug < TaskifyTheme.Tracking.normal)
        #expect(TaskifyTheme.Tracking.normal < TaskifyTheme.Tracking.eyebrow)

        for shadow in [
            TaskifyTheme.Elevation.subtle,
            TaskifyTheme.Elevation.floatingContact,
            TaskifyTheme.Elevation.floatingAmbient,
        ] {
            #expect(shadow.darkOpacity > shadow.lightOpacity)
        }
    }

    @Test("calendar pane layout balances side-by-side, stacked, and collapsed modes cleanly")
    func calendarPaneLayoutModes() {
        let defaultCanvasWidth = TaskifyTheme.Layout.defaultWindowWidth
            - TaskifyTheme.Layout.sidebarRailWidth
            - TaskifyTheme.Layout.workspaceCanvasInset
        let defaultCanvasHeight = TaskifyTheme.Layout.defaultWindowHeight
            - TaskifyTheme.Layout.workspaceCanvasInset * 2
        let defaultCanvas = CGSize(width: defaultCanvasWidth, height: defaultCanvasHeight)

        // Default launch uses side-by-side with 272pt agenda, giving >= 105pt per day column.
        let defaultMode = CalendarPaneLayout.resolve(
            canvasSize: defaultCanvas,
            showsAgenda: true,
            hasSelectedTask: false
        )
        #expect(defaultMode == .sideBySide(trailingWidth: 272))
        let defaultDayColumnWidth = (defaultCanvasWidth - 272 - 1 - 6) / 7
        #expect(defaultDayColumnWidth >= 105)

        // Hidden agenda with no selected task uses full-width gridOnly.
        #expect(
            CalendarPaneLayout.resolve(
                canvasSize: defaultCanvas,
                showsAgenda: false,
                hasSelectedTask: false
            ) == .gridOnly
        )

        // Selecting a task auto-reveals the pane even when agenda was hidden.
        #expect(
            CalendarPaneLayout.resolve(
                canvasSize: defaultCanvas,
                showsAgenda: false,
                hasSelectedTask: true
            ) == .sideBySide(trailingWidth: 272)
        )

        // Below the side-by-side breakpoint (e.g. 1040×680, 900×700, 800×600 with sidebar),
        // the pane stacks neatly underneath so the month grid retains full width.
        let narrow900Canvas = CGSize(width: 900 - 224, height: 700 - 16)
        let stackedAgenda = CalendarPaneLayout.resolve(
            canvasSize: narrow900Canvas,
            showsAgenda: true,
            hasSelectedTask: false
        )
        #expect(stackedAgenda.isStacked)
        if case .stacked(let bottomHeight) = stackedAgenda {
            #expect(bottomHeight >= 164 && bottomHeight <= 236)
        }

        // Task inspector in stacked mode gets slightly more vertical breathing room than agenda.
        let stackedInspector = CalendarPaneLayout.resolve(
            canvasSize: narrow900Canvas,
            showsAgenda: false,
            hasSelectedTask: true
        )
        if case .stacked(let agendaHeight) = stackedAgenda,
           case .stacked(let inspectorHeight) = stackedInspector {
            #expect(inspectorHeight > agendaHeight)
            #expect(inspectorHeight <= narrow900Canvas.height * 0.54)
        } else {
            Issue.record("Expected stacked modes for narrow canvas")
        }

        // Minimum window size 800×500 stays bounded so the grid never collapses.
        let minCanvas = CGSize(width: 800 - 224, height: 500 - 16)
        let minMode = CalendarPaneLayout.resolve(
            canvasSize: minCanvas,
            showsAgenda: true,
            hasSelectedTask: false
        )
        if case .stacked(let bottomHeight) = minMode {
            #expect(bottomHeight <= minCanvas.height * 0.54)
            #expect(minCanvas.height - bottomHeight >= 280)
        } else {
            Issue.record("Expected stacked mode for minimum window canvas")
        }

        // Exact breakpoint boundary switches to side-by-side at 880pt.
        #expect(
            CalendarPaneLayout.resolve(
                canvasSize: CGSize(width: 879, height: 700),
                showsAgenda: true,
                hasSelectedTask: false
            ).isStacked
        )
        #expect(
            CalendarPaneLayout.resolve(
                canvasSize: CGSize(width: 880, height: 700),
                showsAgenda: true,
                hasSelectedTask: false
            ) == .sideBySide(trailingWidth: 272)
        )
    }

    private func expectColor(
        _ color: NSColor,
        hex: UInt32,
        alpha: CGFloat = 1,
        for appearance: NSAppearance.Name
    ) {
        expectEquivalent(
            TaskifyTheme.Palette.resolve(color, for: appearance),
            TaskifyTheme.Palette.Swatch(hex: hex, alpha: alpha)
        )
    }

    private func expectEquivalent(
        _ actual: TaskifyTheme.Palette.Swatch,
        _ expected: TaskifyTheme.Palette.Swatch
    ) {
        let tolerance: CGFloat = 0.000001
        #expect(abs(actual.red - expected.red) < tolerance)
        #expect(abs(actual.green - expected.green) < tolerance)
        #expect(abs(actual.blue - expected.blue) < tolerance)
        #expect(abs(actual.alpha - expected.alpha) < tolerance)
    }

    private func contrastRatio(
        _ foreground: TaskifyTheme.Palette.Swatch,
        on background: TaskifyTheme.Palette.Swatch
    ) -> Double {
        func linearize(_ component: CGFloat) -> Double {
            let value = Double(component)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }

        let foregroundLuminance = 0.2126 * linearize(foreground.red)
            + 0.7152 * linearize(foreground.green)
            + 0.0722 * linearize(foreground.blue)
        let backgroundLuminance = 0.2126 * linearize(background.red)
            + 0.7152 * linearize(background.green)
            + 0.0722 * linearize(background.blue)
        let lighter = max(foregroundLuminance, backgroundLuminance)
        let darker = min(foregroundLuminance, backgroundLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }
}
