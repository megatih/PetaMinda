import SwiftUI

struct DocumentView: View {
    let document: MapDocument
    var body: some View {
        if document.awaitingRead {
            ProgressView("Reading map…").frame(minWidth: 450, minHeight: 340)
        } else if document.isLocked {
            UnlockView() { value in try await document.unlock(value) }
        } else {
            ContentView(document: document)
        }
    }
}

struct UnlockView: View {
    var archive = false
    let unlock: (String) async throws -> Void
    @State private var value = ""
    @State private var issue: String?
    @State private var work: Task<Void, Never>?
    @Environment(\.dismissWindow) private var dismissWindow
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill").font(.system(size: 38)).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(archive ? "Unlock Travel Pack" : "Unlock Map").font(.title2.bold())
            if archive {
                Text("Create an editable copy with the same password.").foregroundStyle(.secondary)
            }
            SecureField("Password", text: $value).textFieldStyle(.roundedBorder).focused($focused)
                .accessibilityIdentifier("unlock-password").controlSize(.large)
                .disabled(work != nil)
                .onSubmit { begin() }
            if let issue { Text(issue).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                if work != nil { ProgressView().controlSize(.small) }
                Spacer()
                Button("Close", role: .cancel) {
                    work?.cancel(); dismissWindow()
                }.keyboardShortcut(.cancelAction)
                Button("Unlock") { begin() }.keyboardShortcut(.defaultAction)
                    .disabled(value.isEmpty || work != nil).accessibilityIdentifier("unlock-map")
            }
        }.multilineTextAlignment(.center).frame(width: 322)
            .frame(minWidth: 450, maxWidth: .infinity, minHeight: 340, maxHeight: .infinity)
            .onAppear { focused = true }
            .onDisappear {
                work?.cancel(); value = ""
            }
    }

    private func begin() {
        guard work == nil, !value.isEmpty else { return }
        issue = nil
        work = Task {
            defer { work = nil; value = "" }
            do { try await unlock(value) } catch is CancellationError {} catch {
                issue = error.localizedDescription; focused = true
            }
        }
    }
}
