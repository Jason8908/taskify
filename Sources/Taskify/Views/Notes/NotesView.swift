import Foundation
import SwiftUI

struct NotesSectionView: View {
    var navigation: AppNavigationState? = nil

    @Environment(\.appDatabase) private var database
    @ViewState private var viewModel: NotesViewModel?

    var body: some View {
        Group {
            if let viewModel {
                NotesView(
                    viewModel: viewModel,
                    navigation: navigation
                )
            } else if database == nil {
                EmptyStateView(
                    systemImage: AppSection.notes.systemImage,
                    title: "Notes unavailable",
                    message: "The local database could not be opened."
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(TaskifyTheme.Colors.canvas)
            } else {
                TaskifyTheme.Colors.canvas
            }
        }
        .onAppear {
            guard let database else { return }
            if viewModel == nil {
                let model = NotesViewModel(
                    noteStore: database.notes,
                    taskStore: database.tasks
                )
                model.startObserving()
                viewModel = model
            } else {
                viewModel?.startObserving()
            }
        }
        .onDisappear {
            viewModel?.stopObserving()
        }
    }
}

struct NotesView: View {
    @Bindable var viewModel: NotesViewModel
    var navigation: AppNavigationState?
    var referenceDate: Date
    var calendar: Calendar
    var locale: Locale

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.taskifyModalPresented) private var isModalPresented
    @ViewState private var isNewNoteHovered = false
    @ViewState private var isClearSearchHovered = false
    @ViewState private var pendingFocusTitleNoteId: UUID?
    @ViewState private var deletingNoteIds: Set<UUID> = []
    @FocusState private var isSearchFocused: Bool

    init(
        viewModel: NotesViewModel,
        navigation: AppNavigationState? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) {
        self.viewModel = viewModel
        self.navigation = navigation
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
    }

    var body: some View {
        GeometryReader { proxy in
            let listWidth = resolvedNoteListWidth(for: proxy.size.width)

            HStack(spacing: 0) {
                noteListColumn
                    .frame(width: listWidth)
                    .frame(maxHeight: .infinity)
                    .background(TaskifyTheme.Colors.inspector)

                TaskifyHairline(.vertical)

                editorColumn
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(TaskifyTheme.Colors.canvas)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.canvas)
        .onAppear {
            handlePendingNewNoteIfNeeded()
            handlePendingSearchFocusIfNeeded()
        }
        .onChange(of: navigation?.pendingNewNoteRequestID) { _, _ in
            handlePendingNewNoteIfNeeded()
        }
        .onChange(of: navigation?.pendingNotesSearchFocusID) { _, _ in
            handlePendingSearchFocusIfNeeded()
        }
        .onKeyPress(.escape) {
            guard !isModalPresented else { return .ignored }
            if isSearchFocused {
                isSearchFocused = false
                if viewModel.isSearching {
                    viewModel.clearSearch()
                }
                return .handled
            }
            if viewModel.isSearching {
                viewModel.clearSearch()
                return .handled
            }
            if viewModel.selectedNote != nil {
                withAnimation(TaskifyTheme.Animation.smooth) {
                    viewModel.clearSelection()
                }
                return .handled
            }
            return .ignored
        }
    }

    private func resolvedNoteListWidth(for totalWidth: CGFloat) -> CGFloat {
        let preferred = TaskifyTheme.Layout.noteListColumnWidth
        guard totalWidth > 0 else { return preferred }
        return min(preferred, max(216, totalWidth * 0.38))
    }

    private func handlePendingNewNoteIfNeeded() {
        guard let navigation,
              let requestID = navigation.pendingNewNoteRequestID,
              navigation.consumeNewNoteRequest(requestID)
        else { return }
        createNewNote()
    }

    private func handlePendingSearchFocusIfNeeded() {
        guard let navigation,
              let requestID = navigation.pendingNotesSearchFocusID,
              navigation.consumeNotesSearchFocus(requestID)
        else { return }
        isSearchFocused = true
    }

    // MARK: - Left Column (Note List)

    private var headerCount: Int? {
        if viewModel.isSearching {
            return viewModel.filteredCount
        }
        return viewModel.totalCount > 0 ? viewModel.totalCount : nil
    }

    private var noteListColumn: some View {
        VStack(spacing: 0) {
            SectionHeaderView(
                AppSection.notes.title,
                count: headerCount,
                showsDivider: false
            ) {
                newNoteButton
            }
            .padding(.horizontal, 20)
            .padding(.top, TaskifyTheme.Layout.contentVerticalPadding)
            .padding(.bottom, TaskifyTheme.Spacing.md)

            TaskifyHairline()

            VStack(spacing: TaskifyTheme.Spacing.xs) {
                searchBar

                if let errorMessage = viewModel.errorMessage {
                    errorStrip(errorMessage)
                }
            }
            .padding(.horizontal, TaskifyTheme.Spacing.sm)
            .padding(.top, TaskifyTheme.Spacing.sm)
            .padding(.bottom, TaskifyTheme.Spacing.xs)

            if viewModel.filteredNotes.isEmpty {
                listEmptyStateContainer
            } else {
                noteListScrollView
            }
        }
    }

    private var newNoteButton: some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)

        return Button {
            createNewNote()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(
                    isNewNoteHovered
                        ? TaskifyTheme.Colors.notes
                        : TaskifyTheme.Colors.textSecondary
                )
                .frame(width: 26, height: 26)
                .background(
                    shape
                        .fill(
                            isNewNoteHovered
                                ? TaskifyTheme.Colors.notesFill
                                : TaskifyTheme.Colors.elevatedSurface
                        )
                )
                .overlay(
                    shape
                        .strokeBorder(
                            isNewNoteHovered
                                ? TaskifyTheme.Colors.notesBorder
                                : (colorScheme == .dark ? TaskifyTheme.Colors.subtleBorder : TaskifyTheme.Colors.hairline),
                            lineWidth: 1
                        )
                )
                .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.small)
                .shadow(
                    color: TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                    radius: isNewNoteHovered ? 1.5 : 1,
                    y: 0.75
                )
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isNewNoteHovered = hovering
            }
        }
        .help("New Note (⇧⌘N)")
        .accessibilityLabel("New Note")
        .accessibilityHint("Shortcut ⇧⌘N")
    }

    private var searchBar: some View {
        let searchShape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
        let isSearchActive = isSearchFocused || viewModel.isSearching

        return HStack(spacing: TaskifyTheme.Spacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(isSearchActive ? TaskifyTheme.Colors.notes : TaskifyTheme.Colors.textTertiary)
                .accessibilityHidden(true)

            TextField(
                "Search notes",
                text: $viewModel.searchQuery,
                prompt: Text("Search notes…").foregroundStyle(TaskifyTheme.Colors.textTertiary)
            )
            .textFieldStyle(.plain)
            .font(TaskifyTheme.Typography.callout)
            .foregroundStyle(TaskifyTheme.Colors.textPrimary)
            .focused($isSearchFocused)
            .accessibilityLabel("Search notes")
            .accessibilityHint("Shortcut ⌘F")

            if !viewModel.searchQuery.isEmpty {
                Button {
                    viewModel.clearSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12.5))
                        .foregroundStyle(
                            isClearSearchHovered
                                ? TaskifyTheme.Colors.textSecondary
                                : TaskifyTheme.Colors.textTertiary
                        )
                        .frame(width: 18, height: 18)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(TaskifyTheme.Animation.quick) {
                        isClearSearchHovered = hovering
                    }
                }
                .help("Clear Search")
                .accessibilityLabel("Clear Search")
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(
            searchShape
                .fill(searchBarBackground)
        )
        .overlay(
            searchShape
                .strokeBorder(searchBarBorder, lineWidth: 1)
        )
        .animation(TaskifyTheme.Animation.quick, value: isSearchFocused)
        .animation(TaskifyTheme.Animation.quick, value: viewModel.searchQuery.isEmpty)
        .help("Search notes (⌘F)")
    }

    private var searchBarBackground: Color {
        if isSearchFocused {
            return TaskifyTheme.Colors.elevatedSurface
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.canvas
            : TaskifyTheme.Colors.elevatedSurface
    }

    private var searchBarBorder: Color {
        if isSearchFocused {
            return TaskifyTheme.Colors.notes.opacity(0.55)
        }
        if viewModel.isSearching {
            return TaskifyTheme.Colors.notesBorder
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.subtleBorder
            : TaskifyTheme.Colors.hairline
    }

    private func errorStrip(_ message: String) -> some View {
        HStack(spacing: TaskifyTheme.Spacing.xs) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 12, weight: .medium))

            Text(message)
                .font(TaskifyTheme.Typography.caption)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .foregroundStyle(TaskifyTheme.Colors.overdue)
        .padding(.horizontal, TaskifyTheme.Spacing.xs + 2)
        .padding(.vertical, TaskifyTheme.Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .fill(TaskifyTheme.Colors.overdueFill)
        )
    }

    private var noteListScrollView: some View {
        ScrollView {
            LazyVStack(spacing: 4) {
                ForEach(viewModel.filteredNotes) { note in
                    NoteRowView(
                        note: note,
                        linkedTask: viewModel.linkedTask(for: note),
                        isSelected: viewModel.selectedNoteId == note.id,
                        referenceDate: referenceDate,
                        calendar: calendar,
                        locale: locale,
                        onSelect: {
                            withAnimation(TaskifyTheme.Animation.quick) {
                                viewModel.selectNote(note.id)
                            }
                        },
                        onDelete: {
                            deleteNote(id: note.id)
                        }
                    )
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, TaskifyTheme.Spacing.xxs)
            .padding(.bottom, TaskifyTheme.Spacing.xl)
        }
    }

    private var listEmptyStateContainer: some View {
        VStack(spacing: 0) {
            Spacer(minLength: TaskifyTheme.Spacing.lg)

            if viewModel.isSearching {
                NoteListEmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "No matches",
                    message: "No notes match \"\(viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines))\".",
                    actionTitle: "Clear Search",
                    action: {
                        viewModel.clearSearch()
                    }
                )
            } else {
                NoteListEmptyStateView(
                    systemImage: AppSection.notes.systemImage,
                    title: "No notes yet",
                    message: "Capture ideas or link reference notes to your tasks."
                )
            }

            Spacer(minLength: TaskifyTheme.Spacing.xxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Right Column (Editor)

    @ViewBuilder
    private var editorColumn: some View {
        if let selectedNote = viewModel.selectedNote {
            NoteEditorView(
                note: selectedNote,
                linkedTask: viewModel.linkedTask(for: selectedNote),
                linkableTasks: viewModel.linkableTasks(for: selectedNote),
                focusTitleNoteId: pendingFocusTitleNoteId,
                referenceDate: referenceDate,
                calendar: calendar,
                locale: locale,
                onConsumeFocusTitle: {
                    pendingFocusTitleNoteId = nil
                },
                onUpdateTitle: { id, title in
                    guard !deletingNoteIds.contains(id) else { return }
                    Task { await viewModel.updateTitle(id: id, title: title) }
                },
                onUpdateBody: { id, body in
                    guard !deletingNoteIds.contains(id) else { return }
                    Task { await viewModel.updateBody(id: id, body: body) }
                },
                onSetLinkedTask: { id, taskId in
                    guard !deletingNoteIds.contains(id) else { return }
                    Task { await viewModel.setLinkedTask(id: id, taskId: taskId) }
                },
                onDelete: { id in
                    deleteNote(id: id)
                }
            )
        } else {
            VStack(spacing: 0) {
                Spacer(minLength: TaskifyTheme.Spacing.lg)

                if viewModel.allNotes.isEmpty {
                    NoteEditorialEmptyStateView(
                        systemImage: "square.and.pencil",
                        title: "Ready to write",
                        message: "Start a fresh page for ideas, meeting notes, or reference context linked to your tasks.",
                        actionTitle: "New Note",
                        action: createNewNote
                    )
                } else {
                    NoteEditorialEmptyStateView(
                        systemImage: AppSection.notes.systemImage,
                        title: "No note selected",
                        message: "Choose a note from the list or open a fresh page to begin writing.",
                        actionTitle: "New Note",
                        action: createNewNote
                    )
                }

                Spacer(minLength: TaskifyTheme.Spacing.xxl)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Actions

    private func createNewNote() {
        if viewModel.isSearching {
            viewModel.clearSearch()
        }
        isSearchFocused = false
        Task {
            if let created = await viewModel.createNote() {
                pendingFocusTitleNoteId = created.id
            }
        }
    }

    private func deleteNote(id: UUID) {
        deletingNoteIds.insert(id)
        if pendingFocusTitleNoteId == id {
            pendingFocusTitleNoteId = nil
        }
        Task {
            await viewModel.deleteNote(id: id)
            deletingNoteIds.remove(id)
        }
    }
}

// MARK: - Editorial Stationery Empty States

private struct NoteEditorialEmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.large, style: .continuous)
                    .fill(TaskifyTheme.Colors.notesFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.large, style: .continuous)
                            .strokeBorder(TaskifyTheme.Colors.notesBorder, lineWidth: 1)
                    )
                    .frame(width: 48, height: 48)

                Image(systemName: systemImage)
                    .font(.system(size: 19, weight: .regular))
                    .foregroundStyle(TaskifyTheme.Colors.notes)
            }
            .accessibilityHidden(true)

            Text(title)
                .font(TaskifyTheme.Typography.editorialTitle)
                .tracking(TaskifyTheme.Tracking.editorial)
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                .padding(.top, 16)

            Capsule()
                .fill(TaskifyTheme.Colors.notes.opacity(0.32))
                .frame(width: 28, height: 1.5)
                .padding(.vertical, 12)
                .accessibilityHidden(true)

            Text(message)
                .font(TaskifyTheme.Typography.body)
                .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3.5)
                .frame(maxWidth: 280)

            NoteStationeryActionButton(
                title: actionTitle,
                systemImage: "plus",
                action: action
            )
            .padding(.top, 20)
        }
        .padding(.horizontal, TaskifyTheme.Spacing.lg)
    }
}

private struct NoteListEmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: TaskifyTheme.Spacing.sm) {
            ZStack {
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                    .fill(TaskifyTheme.Colors.subtleFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                            .strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 1)
                    )
                    .frame(width: 38, height: 38)

                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
            }
            .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text(title)
                    .font(TaskifyTheme.Typography.noteRowTitle)
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)

                Text(message)
                    .font(TaskifyTheme.Typography.caption)
                    .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2.5)
            }

            if let actionTitle, let action {
                NoteStationeryActionButton(
                    title: actionTitle,
                    systemImage: nil,
                    isCompact: true,
                    action: action
                )
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: 210)
        .padding(.horizontal, TaskifyTheme.Spacing.md)
    }
}

private struct NoteStationeryActionButton: View {
    let title: String
    let systemImage: String?
    var isCompact: Bool = false
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @ViewState private var isHovered = false

    private var buttonShape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: isCompact ? TaskifyTheme.Radius.small : TaskifyTheme.Radius.medium,
            style: .continuous
        )
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(TaskifyTheme.Colors.notes)
                }

                Text(title)
                    .font(
                        (isCompact ? TaskifyTheme.Typography.caption : TaskifyTheme.Typography.callout)
                            .weight(.medium)
                    )
                    .foregroundStyle(
                        isHovered
                            ? TaskifyTheme.Colors.notes
                            : TaskifyTheme.Colors.textPrimary
                    )
            }
            .padding(.horizontal, isCompact ? 11 : 14)
            .padding(.vertical, isCompact ? 5.5 : 7.5)
            .background(
                buttonShape
                    .fill(
                        isHovered
                            ? TaskifyTheme.Colors.notesFill
                            : TaskifyTheme.Colors.elevatedSurface
                    )
            )
            .overlay(
                buttonShape
                    .strokeBorder(
                        isHovered
                            ? TaskifyTheme.Colors.notesBorder
                            : (colorScheme == .dark ? TaskifyTheme.Colors.subtleBorder : TaskifyTheme.Colors.hairline),
                        lineWidth: 1
                    )
            )
            .taskifyTopRim(cornerRadius: isCompact ? TaskifyTheme.Radius.small : TaskifyTheme.Radius.medium)
            .shadow(
                color: TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                radius: TaskifyTheme.Elevation.subtle.radius,
                y: TaskifyTheme.Elevation.subtle.y
            )
            .contentShape(buttonShape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
    }
}
