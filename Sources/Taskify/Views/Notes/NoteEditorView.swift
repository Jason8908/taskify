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
        GeometryReader { proxy in
            let paneWidth = proxy.size.width

            VStack(alignment: .leading, spacing: 0) {
                topBar(paneWidth: paneWidth)

                TaskifyHairline()

                writingSurface(paneWidth: paneWidth)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(TaskifyTheme.Colors.canvas)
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

    private func isCompactPane(_ paneWidth: CGFloat) -> Bool {
        paneWidth < 460
    }

    private func topBarHorizontalPadding(for paneWidth: CGFloat) -> CGFloat {
        isCompactPane(paneWidth) ? 16 : 24
    }

    private func editorHorizontalPadding(for paneWidth: CGFloat) -> CGFloat {
        if paneWidth < 460 {
            return 20
        }
        if paneWidth < 540 {
            return 28
        }
        return TaskifyTheme.Layout.noteEditorHorizontalPadding
    }

    private func topBar(paneWidth: CGFloat) -> some View {
        let compact = isCompactPane(paneWidth)

        return HStack(spacing: compact ? TaskifyTheme.Spacing.xs : TaskifyTheme.Spacing.sm) {
            taskLinkMenu(isCompact: compact)

            Spacer(minLength: TaskifyTheme.Spacing.xs)

            metadataView(isCompact: compact)

            deleteButton
        }
        .frame(height: 32)
        .padding(.horizontal, topBarHorizontalPadding(for: paneWidth))
        .padding(.top, TaskifyTheme.Layout.contentVerticalPadding)
        .padding(.bottom, TaskifyTheme.Spacing.md)
    }

    private func metadataView(isCompact: Bool) -> some View {
        let wordCount = NoteTextFormatting.wordCountLabel(for: draftBody)
        let timestamp = isCompact
            ? NoteTextFormatting.relativeTimestamp(
                for: note.updatedAt,
                relativeTo: referenceDate,
                calendar: calendar,
                locale: locale
            )
            : NoteTextFormatting.updatedLabel(
                for: note.updatedAt,
                relativeTo: referenceDate,
                calendar: calendar,
                locale: locale
            )

        return HStack(spacing: 5) {
            if let wordCount {
                Text(wordCount)
                Text("·")
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.65))
                    .accessibilityHidden(true)
            }
            Text(timestamp)
        }
        .font(TaskifyTheme.Typography.monoMeta)
        .foregroundStyle(TaskifyTheme.Colors.textTertiary)
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .layoutPriority(1)
        .accessibilityElement(children: .combine)
    }

    private func taskLinkMenu(isCompact: Bool) -> some View {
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
        .frame(maxWidth: isCompact ? 190 : 260, alignment: .leading)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isLinkHovered = hovering
            }
        }
        .help(linkedTask.map { "Linked to \($0.title)" } ?? "Link this note to a task")
        .accessibilityLabel(linkedTask.map { "Linked task: \($0.title)" } ?? "Link task")
    }

    private var taskLinkPillLabel: some View {
        let isCompletedLink = linkedTask?.status == .done
        let pillShape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)

        return HStack(spacing: 5) {
            Image(systemName: isCompletedLink ? "checkmark.circle.fill" : "checklist")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(linkPillIconForeground)

            Text(linkedTask?.title ?? "Link task")
                .font(TaskifyTheme.Typography.caption.weight(linkedTask != nil ? .medium : .regular))
                .lineLimit(1)
                .truncationMode(.tail)

            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 8.5, weight: .semibold))
                .opacity(0.6)
        }
        .foregroundStyle(linkPillForeground)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            pillShape
                .fill(linkPillBackground)
        )
        .overlay(
            pillShape
                .strokeBorder(linkPillBorder, lineWidth: 1)
        )
        .contentShape(pillShape)
    }

    private var linkPillIconForeground: Color {
        if let linkedTask {
            return linkedTask.status == .done
                ? TaskifyTheme.Colors.notes.opacity(0.75)
                : TaskifyTheme.Colors.notes
        }
        return isLinkHovered ? TaskifyTheme.Colors.notes : TaskifyTheme.Colors.textTertiary
    }

    private var linkPillForeground: Color {
        if let linkedTask {
            return linkedTask.status == .done
                ? TaskifyTheme.Colors.textSecondary
                : TaskifyTheme.Colors.notes
        }
        return isLinkHovered ? TaskifyTheme.Colors.notes : TaskifyTheme.Colors.textSecondary
    }

    private var linkPillBackground: Color {
        if linkedTask != nil {
            return isLinkHovered ? TaskifyTheme.Colors.notesHoverFill : TaskifyTheme.Colors.notesFill
        }
        return isLinkHovered ? TaskifyTheme.Colors.notesFill : TaskifyTheme.Colors.subtleFill
    }

    private var linkPillBorder: Color {
        if linkedTask != nil {
            return TaskifyTheme.Colors.notesBorder
        }
        return isLinkHovered
            ? TaskifyTheme.Colors.notesBorder
            : TaskifyTheme.Colors.hairline.opacity(0.8)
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

    private func writingSurface(paneWidth: CGFloat) -> some View {
        let compact = isCompactPane(paneWidth)
        let horizontalPadding = editorHorizontalPadding(for: paneWidth)
        let verticalPadding = compact ? 22 : TaskifyTheme.Layout.noteEditorVerticalPadding

        return VStack(alignment: .leading, spacing: 18) {
            TextField(
                NoteTextFormatting.untitledPlaceholder,
                text: $draftTitle,
                prompt: Text(NoteTextFormatting.untitledPlaceholder)
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.65)),
                axis: .vertical
            )
            .textFieldStyle(.plain)
            .font(
                compact
                    ? Font.system(size: 22, weight: .semibold, design: .serif)
                    : TaskifyTheme.Typography.noteTitle
            )
            .tracking(TaskifyTheme.Tracking.editorial)
            .foregroundStyle(TaskifyTheme.Colors.textPrimary)
            .lineLimit(1...4)
            .focused($focusedField, equals: .title)
            .onSubmit {
                flushTitle(for: editingNoteId)
                focusedField = .body
            }
            .accessibilityLabel("Note title")

            ZStack(alignment: .topLeading) {
                TextEditor(text: $draftBody)
                    .font(TaskifyTheme.Typography.noteBody)
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                    .lineSpacing(TaskifyTheme.Typography.noteBodyLineSpacing)
                    .scrollContentBackground(.hidden)
                    .focused($focusedField, equals: .body)
                    .padding(.horizontal, -3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .accessibilityLabel("Note body")

                if draftBody.isEmpty {
                    Text("Start writing…")
                        .font(TaskifyTheme.Typography.noteBody)
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.72))
                        .padding(.leading, 2)
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: TaskifyTheme.Layout.noteReadableMeasure, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, horizontalPadding)
        .padding(.top, verticalPadding)
        .padding(.bottom, 4)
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
