import Foundation
import SwiftUI

struct NoteEditorView: View {
    let note: Note
    let linkedTask: TaskItem?
    let linkableTasks: [TaskItem]
    var focusTitleNoteId: UUID?
    var referenceDate: Date = Date()
    var calendar: Calendar = .current
    var locale: Locale = .autoupdatingCurrent
    let onConsumeFocusTitle: () -> Void
    let onUpdateTitle: (UUID, String) -> Void
    let onUpdateBody: (UUID, String) -> Void
    let onSetLinkedTask: (UUID, UUID?) -> Void
    let onDelete: (UUID) -> Void

    @ViewState private var editingNoteId: UUID
    @ViewState private var draftTitle: String
    @ViewState private var draftBody: String
    @ViewState private var lastSyncedTitle: String
    @ViewState private var lastSyncedBody: String
    @ViewState private var titleSaveTask: Task<Void, Never>?
    @ViewState private var bodySaveTask: Task<Void, Never>?
    @ViewState private var suppressFlushOnDisappear = false
    @ViewState private var isLinkHovered = false
    @ViewState private var isDeleteHovered = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case title
        case body
    }

    init(
        note: Note,
        linkedTask: TaskItem?,
        linkableTasks: [TaskItem],
        focusTitleNoteId: UUID? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        onConsumeFocusTitle: @escaping () -> Void = {},
        onUpdateTitle: @escaping (UUID, String) -> Void,
        onUpdateBody: @escaping (UUID, String) -> Void,
        onSetLinkedTask: @escaping (UUID, UUID?) -> Void,
        onDelete: @escaping (UUID) -> Void
    ) {
        self.note = note
        self.linkedTask = linkedTask
        self.linkableTasks = linkableTasks
        self.focusTitleNoteId = focusTitleNoteId
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.onConsumeFocusTitle = onConsumeFocusTitle
        self.onUpdateTitle = onUpdateTitle
        self.onUpdateBody = onUpdateBody
        self.onSetLinkedTask = onSetLinkedTask
        self.onDelete = onDelete
        _editingNoteId = ViewState(wrappedValue: note.id)
        _draftTitle = ViewState(wrappedValue: note.title)
        _draftBody = ViewState(wrappedValue: note.body)
        _lastSyncedTitle = ViewState(wrappedValue: note.title)
        _lastSyncedBody = ViewState(wrappedValue: note.body)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar

            TaskifyHairline()

            writingSurface
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.canvas)
        .onAppear {
            applyPendingTitleFocusIfNeeded()
        }
        .onChange(of: focusTitleNoteId) { _, _ in
            applyPendingTitleFocusIfNeeded()
        }
        .onChange(of: draftTitle) { _, newValue in
            if newValue.contains(where: \.isNewline) {
                let sanitized = newValue
                    .components(separatedBy: .newlines)
                    .joined(separator: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                draftTitle = sanitized
                flushTitle(for: editingNoteId)
                focusedField = .body
                return
            }
            scheduleTitleSave()
        }
        .onChange(of: draftBody) { _, _ in
            scheduleBodySave()
        }
        .onChange(of: focusedField) { oldValue, _ in
            if oldValue == .title {
                flushTitle(for: editingNoteId)
            } else if oldValue == .body {
                flushBody(for: editingNoteId)
            }
        }
        .onChange(of: note.id) { oldId, newId in
            flushPendingEdits(for: oldId)
            editingNoteId = newId
            draftTitle = note.title
            draftBody = note.body
            lastSyncedTitle = note.title
            lastSyncedBody = note.body
            suppressFlushOnDisappear = false
            focusedField = nil
            applyPendingTitleFocusIfNeeded()
        }
        .onChange(of: note.title) { _, newTitle in
            guard note.id == editingNoteId else { return }
            lastSyncedTitle = newTitle
            if focusedField != .title, titleSaveTask == nil, draftTitle != newTitle {
                draftTitle = newTitle
            }
        }
        .onChange(of: note.body) { _, newBody in
            guard note.id == editingNoteId else { return }
            lastSyncedBody = newBody
            if focusedField != .body, bodySaveTask == nil, draftBody != newBody {
                draftBody = newBody
            }
        }
        .onDisappear {
            guard !suppressFlushOnDisappear else {
                cancelPendingSaves()
                return
            }
            flushPendingEdits(for: editingNoteId)
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: TaskifyTheme.Spacing.sm) {
            taskLinkMenu

            Spacer(minLength: TaskifyTheme.Spacing.sm)

            Text(
                NoteTextFormatting.updatedLabel(
                    for: note.updatedAt,
                    relativeTo: referenceDate,
                    calendar: calendar,
                    locale: locale
                )
            )
            .font(TaskifyTheme.Typography.caption)
            .foregroundStyle(TaskifyTheme.Colors.textTertiary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)

            deleteButton
        }
        .frame(height: 32)
        .padding(.horizontal, TaskifyTheme.Layout.contentHorizontalPadding)
        .padding(.top, TaskifyTheme.Layout.contentVerticalPadding)
        .padding(.bottom, TaskifyTheme.Spacing.md)
    }

    private var taskLinkMenu: some View {
        Menu {
            if linkableTasks.isEmpty {
                Text("No active tasks")
            } else {
                ForEach(linkableTasks) { task in
                    Button {
                        onSetLinkedTask(note.id, task.id)
                    } label: {
                        if note.taskId == task.id {
                            Label(taskMenuTitle(for: task), systemImage: "checkmark")
                        } else {
                            Text(taskMenuTitle(for: task))
                        }
                    }
                }
            }

            if note.taskId != nil {
                Divider()

                Button("Unlink Task") {
                    onSetLinkedTask(note.id, nil)
                }
            }
        } label: {
            taskLinkPillLabel
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 260, alignment: .leading)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isLinkHovered = hovering
            }
        }
        .help(linkedTask.map { "Linked to \($0.title)" } ?? "Link this note to a task")
        .accessibilityLabel(linkedTask.map { "Linked task: \($0.title)" } ?? "Link task")
    }

    private var taskLinkPillLabel: some View {
        HStack(spacing: 5) {
            Image(systemName: "checklist")
                .font(.system(size: 11, weight: .medium))

            Text(linkedTask?.title ?? "Link task")
                .font(TaskifyTheme.Typography.caption.weight(linkedTask != nil ? .medium : .regular))
                .lineLimit(1)
                .truncationMode(.tail)

            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 8.5, weight: .semibold))
                .opacity(0.65)
        }
        .foregroundStyle(linkPillForeground)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .fill(linkPillBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .strokeBorder(linkPillBorder, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
    }

    private var linkPillForeground: Color {
        if linkedTask != nil {
            TaskifyTheme.Colors.today
        } else if isLinkHovered {
            TaskifyTheme.Colors.textPrimary
        } else {
            TaskifyTheme.Colors.textSecondary
        }
    }

    private var linkPillBackground: Color {
        if linkedTask != nil {
            isLinkHovered ? Color.accentColor.opacity(0.16) : TaskifyTheme.Colors.todayFill
        } else if isLinkHovered {
            TaskifyTheme.Colors.hoverFill
        } else {
            TaskifyTheme.Colors.subtleFill
        }
    }

    private var linkPillBorder: Color {
        linkedTask != nil ? TaskifyTheme.Colors.today.opacity(0.22) : .clear
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            suppressFlushOnDisappear = true
            cancelPendingSaves()
            onDelete(note.id)
        } label: {
            Image(systemName: "trash")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(
                    isDeleteHovered
                        ? TaskifyTheme.Colors.overdue
                        : TaskifyTheme.Colors.textTertiary
                )
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isDeleteHovered ? TaskifyTheme.Colors.overdueFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isDeleteHovered = hovering
            }
        }
        .help("Delete Note")
        .accessibilityLabel("Delete Note")
    }

    // MARK: - Writing Surface

    private var writingSurface: some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.md) {
            TextField(
                NoteTextFormatting.untitledPlaceholder,
                text: $draftTitle,
                prompt: Text(NoteTextFormatting.untitledPlaceholder)
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary),
                axis: .vertical
            )
            .textFieldStyle(.plain)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(TaskifyTheme.Colors.textPrimary)
            .lineSpacing(3)
            .lineLimit(1...4)
            .fixedSize(horizontal: false, vertical: true)
            .focused($focusedField, equals: .title)
            .onSubmit {
                flushTitle(for: editingNoteId)
                focusedField = .body
            }
            .accessibilityLabel("Note title")

            ZStack(alignment: .topLeading) {
                TextEditor(text: $draftBody)
                    .font(.system(size: 14))
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                    .lineSpacing(5)
                    .scrollContentBackground(.hidden)
                    .focused($focusedField, equals: .body)
                    .padding(.horizontal, -5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .accessibilityLabel("Note body")

                if draftBody.isEmpty {
                    Text("Start writing…")
                        .font(.system(size: 14))
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.85))
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: 680, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, TaskifyTheme.Layout.contentHorizontalPadding)
        .padding(.top, TaskifyTheme.Spacing.lg)
        .padding(.bottom, TaskifyTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Helpers

    private func taskMenuTitle(for task: TaskItem) -> String {
        task.status == .done ? "\(task.title) (Done)" : task.title
    }

    private func applyPendingTitleFocusIfNeeded() {
        guard focusTitleNoteId == note.id else { return }
        focusedField = .title
        onConsumeFocusTitle()
    }

    // MARK: - Auto-save

    private func scheduleTitleSave() {
        titleSaveTask?.cancel()
        titleSaveTask = nil

        guard editingNoteId == note.id else { return }
        let normalized = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized != lastSyncedTitle else { return }

        let targetId = editingNoteId
        titleSaveTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            lastSyncedTitle = normalized
            titleSaveTask = nil
            onUpdateTitle(targetId, normalized)
        }
    }

    private func scheduleBodySave() {
        bodySaveTask?.cancel()
        bodySaveTask = nil

        guard editingNoteId == note.id else { return }
        let pendingBody = draftBody
        guard pendingBody != lastSyncedBody else { return }

        let targetId = editingNoteId
        bodySaveTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            lastSyncedBody = pendingBody
            bodySaveTask = nil
            onUpdateBody(targetId, pendingBody)
        }
    }

    private func flushTitle(for id: UUID) {
        titleSaveTask?.cancel()
        titleSaveTask = nil

        let normalized = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized != lastSyncedTitle {
            lastSyncedTitle = normalized
            onUpdateTitle(id, normalized)
        }
    }

    private func flushBody(for id: UUID) {
        bodySaveTask?.cancel()
        bodySaveTask = nil

        if draftBody != lastSyncedBody {
            lastSyncedBody = draftBody
            onUpdateBody(id, draftBody)
        }
    }

    private func flushPendingEdits(for id: UUID) {
        flushTitle(for: id)
        flushBody(for: id)
    }

    private func cancelPendingSaves() {
        titleSaveTask?.cancel()
        titleSaveTask = nil
        bodySaveTask?.cancel()
        bodySaveTask = nil
    }
}
