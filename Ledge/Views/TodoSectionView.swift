import EventKit
import SwiftUI

/// Displays due-today and overdue `EKReminder` items (max 4 visible, scrollable if more),
/// interactive `14pt` circular checkboxes, and an inline `+ Add to-do` input.
struct TodoSectionView: View {
    let todoService: TodoService
    let onKeyFocusChange: (Bool) -> Void

    @State private var hoveredItemID: String?
    @State private var completingIDs: Set<String> = []
    @State private var isAdding: Bool = false
    @State private var draftTitle: String = ""
    @FocusState private var isInputFocused: Bool

    private let amberColor = Color(red: 0.961, green: 0.620, blue: 0.043).opacity(0.85)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("TO-DO")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(Color.white.opacity(0.40))

            if !todoService.hasFullAccess {
                permissionRow
            } else if todoService.items.isEmpty {
                emptyRow
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(todoService.items) { item in
                            todoRow(for: item)
                        }
                    }
                }
                .frame(maxHeight: todoService.items.count > 4 ? 112 : nil)
            }

            if todoService.hasFullAccess {
                addTodoRow
            }
        }
    }

    @ViewBuilder
    private func todoRow(for item: TodoItem) -> some View {
        let isHovered = hoveredItemID == item.id
        let isCompleting = completingIDs.contains(item.id) || item.isCompleted

        HStack(spacing: 8) {
            Button {
                completeItem(item)
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(
                            isCompleting ? Color.white.opacity(0.28) : Color.white.opacity(0.35),
                            lineWidth: 1.25
                        )
                        .frame(width: 14, height: 14)

                    if isCompleting {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.65))
                    }
                }
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if item.isOverdue && !isCompleting {
                Circle()
                    .fill(amberColor)
                    .frame(width: 6, height: 6)
            }

            Text(item.title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isCompleting ? Color.white.opacity(0.28) : Color.white.opacity(0.95))
                .strikethrough(isCompleting)
                .lineLimit(1)

            Spacer(minLength: 6)

            if item.isOverdue {
                Text(item.wingBadge(now: Date()))
                    .font(.system(size: 11.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(amberColor)
            } else if let dueDate = item.dueDate, item.hasExplicitTime {
                Text(dueDate, format: .dateTime.hour().minute())
                    .font(.system(size: 11.5, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.55))
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isHovered ? Color.white.opacity(0.08) : Color.clear)
        )
        .onHover { hovering in
            hoveredItemID = hovering ? item.id : nil
        }
    }

    @ViewBuilder
    private var addTodoRow: some View {
        if isAdding {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.45))

                TextField("Add to-do...", text: $draftTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(Color.white.opacity(0.95))
                    .focused($isInputFocused)
                    .onSubmit {
                        submitDraft()
                    }
                    .onExitCommand {
                        cancelDraft()
                    }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white.opacity(0.07))
            )
            .onAppear {
                isInputFocused = true
            }
        } else {
            Button {
                beginAdding()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("Add to-do")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(Color.white.opacity(0.45))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var permissionRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "checklist")
                .font(.system(size: 12, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.white.opacity(0.60))

            Text("Reminders access needed for to-dos")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color.white.opacity(0.65))
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                if todoService.authorizationStatus == .notDetermined {
                    Task { await todoService.requestAccess() }
                } else {
                    todoService.openRemindersPrivacySettings()
                }
            } label: {
                Text(todoService.authorizationStatus == .notDetermined ? "Allow" : "Settings")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white.opacity(0.10))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
    }

    private var emptyRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 12, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.white.opacity(0.40))

            Text("No due reminders today")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color.white.opacity(0.50))
        }
        .padding(.vertical, 2)
    }

    private func completeItem(_ item: TodoItem) {
        completingIDs.insert(item.id)
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            todoService.toggleCompletion(for: item)
            completingIDs.remove(item.id)
        }
    }

    private func beginAdding() {
        draftTitle = ""
        isAdding = true
        onKeyFocusChange(true)
    }

    private func submitDraft() {
        let text = draftTitle
        draftTitle = ""
        isAdding = false
        isInputFocused = false
        onKeyFocusChange(false)
        todoService.addReminder(title: text)
    }

    private func cancelDraft() {
        draftTitle = ""
        isAdding = false
        isInputFocused = false
        onKeyFocusChange(false)
    }
}
