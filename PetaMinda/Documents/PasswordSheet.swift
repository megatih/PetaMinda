import AppKit
import MindaFiles
import SwiftUI

struct PasswordFields: View {
    @Binding var password: String
    @Binding var confirmation: String
    var body: some View {
        SecureField("New password", text: $password)
            .accessibilityIdentifier("new-map-password")
        SecureField("Verify", text: $confirmation, prompt: Text("Repeat password"))
            .accessibilityIdentifier("confirm-map-password")
    }
}

struct PasswordSheet: View {
    let editor: EditorSession
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var remove = false
    @State private var revision: Int
    @State private var issue: String?
    @State private var action: Task<Void, Never>?

    init(editor: EditorSession) {
        self.editor = editor
        _revision = State(initialValue: editor.document.revision)
    }

    private var changing: Bool { editor.document.hasPassword }
    private var title: String { remove ? "Remove Password" : changing ? "Change Password" : "Set Password" }
    private var ready: Bool {
        (!changing || !current.isEmpty) && (remove || (!password.isEmpty && !confirmation.isEmpty))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: remove ? "lock.open" : "lock")
                .font(.title2.bold())
            if changing {
                Picker("Protection", selection: $remove) {
                    Text("Change password").tag(false)
                    Text("Remove password").tag(true)
                }.labelsHidden().pickerStyle(.segmented)
            }
            Form {
                if changing {
                    SecureField("Current password", text: $current).accessibilityIdentifier("old-map-password")
                }
                if !remove { PasswordFields(password: $password, confirmation: $confirmation) }
            }.textFieldStyle(.roundedBorder)
            Group {
                if remove {
                    Text("Anyone with access to this file will be able to read it after the next save.")
                } else {
                    Text("Use a long, unique password. If you lose it, PetaMinda can’t recover this map.")
                    Text(
                        "Protection starts with the next save. Earlier versions, exports, previews outside the file and copies on the clipboard can remain readable. Locking clears the undo history."
                    )
                }
            }.foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let issue { Text(issue).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                if action != nil { ProgressView().controlSize(.small) }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(title, role: remove ? .destructive : nil) { apply() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!ready).accessibilityIdentifier("apply-password")
            }
        }.frame(width: 390).padding(22)
            .disabled(action != nil).interactiveDismissDisabled(action != nil)
            .onDisappear {
                action?.cancel(); current = ""; password = ""; confirmation = ""
            }
    }

    private func apply() {
        guard action == nil, ready, let window = NSApp.keyWindow else { return }
        let origin = window.sheetParent ?? window
        guard
            let host = NSDocumentController.shared.document(for: origin)
                ?? (origin.windowController?.document as? NSDocument)
        else { issue = "Reopen this window to change the map password."; return }
        action = Task {
            defer { action = nil }
            do {
                try await editor.document.changeProtection(
                    current: current, new: remove ? nil : password,
                    confirmation: confirmation, revision: revision
                ) {
                    host.updateChangeCount(.changeDone)
                }
                dismiss()
            } catch is CancellationError {} catch { issue = error.localizedDescription }
        }
    }
}

extension EditorSession {
    var canProtect: Bool {
        canPrint && !changingPassword && !locking && !document.isLocked && presentation.stage == nil
            && !presentation.exporting && !planSettings && plan == nil
    }
    func lockDocument() {
        guard canProtect, document.hasPassword else { return }
        locking = true
        Task {
            defer { locking = false }
            do { try await document.lock(undo: undo) } catch is CancellationError {} catch {
                issue = error.localizedDescription
            }
        }
    }
}
