import Foundation
import SwiftUI

struct NotesSectionView: View {
    @Environment(\.appDatabase) private var database
    @ViewState private var viewModel: NotesViewModel?

    var body: some View {
        Group {
            if let viewModel {
                NotesView(viewModel: viewModel)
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
    var referenceDate: Date
    var calendar: Calendar
    var locale: Locale

    @ViewState private var isNewNoteHovered = false
    @ViewState private var isClearSearchHovered = false
    @ViewState private var pendingFocusTitleNoteId: UUID?
    @ViewState private var deletingNoteIds: Set<UUID> = []
    @FocusState private var isSearchFocused: Bool

    private static let listColumnWidth: CGFloat = 272

    init(
        viewModel: NotesViewModel,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) {
        self.viewModel = viewModel
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
    }

    var body: some View {
        HStack(spacing: 0) {
            noteListColumn
                .frame(width: Self.listColumnWidth)
                .frame(maxHeight: .infinity)

            Rectangle()
                .fill(TaskifyTheme.Colors.hairline)
                .frame(width: 1)

            editorColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.canvas)
        .onKeyPress(.escape) {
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
                    .alignmentGuide(.firstTextBaseline) { dimensions in
                        dimensions[VerticalAlignment.center] + 7
                    }
            }
            .frame(height: 32, alignment: .center)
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
        Button {
            createNewNote()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(
                    isNewNoteHovered
                        ? TaskifyTheme.Colors.textPrimary
                        : TaskifyTheme.Colors.textSecondary
                )
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isNewNoteHovered ? TaskifyTheme.Colors.hoverFill : TaskifyTheme.Colors.subtleFill)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isNewNoteHovered = hovering
            }
        }
        .help("New Note")
        .accessibilityLabel("New Note")
    }

    private var searchBar: some View {
        HStack(spacing: TaskifyTheme.Spacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isSearchFocused ? Color.accentColor : TaskifyTheme.Colors.textTertiary)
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
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                .fill(isSearchFocused ? TaskifyTheme.Colors.surface : TaskifyTheme.Colors.subtleFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                .strokeBorder(
                    isSearchFocused
                        ? Color.accentColor.opacity(0.45)
                        : TaskifyTheme.Colors.subtleBorder.opacity(0.7),
                    lineWidth: 1
                )
        )
        .animation(TaskifyTheme.Animation.quick, value: isSearchFocused)
        .animation(TaskifyTheme.Animation.quick, value: viewModel.searchQuery.isEmpty)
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
            LazyVStack(spacing: 2) {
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
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "No matches",
                    message: "No notes match \"\(viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines))\".",
                    actionTitle: "Clear Search",
                    action: {
                        viewModel.clearSearch()
                    }
                )
            } else {
                EmptyStateView(
                    systemImage: AppSection.notes.systemImage,
                    title: "No notes yet",
                    message: "Capture ideas or link reference notes to your tasks.",
                    actionTitle: "New Note",
                    action: {
                        createNewNote()
                    }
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
                    EmptyStateView(
                        systemImage: "square.and.pencil",
                        title: "Ready to write",
                        message: "Create a note to open a calm writing space."
                    )
                } else {
                    EmptyStateView(
                        systemImage: AppSection.notes.systemImage,
                        title: "No note selected",
                        message: "Choose a note from the list or create a new one.",
                        actionTitle: "New Note",
                        action: {
                            createNewNote()
                        }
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
