import SwiftUI

/// The token of a provider tab: the masked value with "Replace" and "Delete", or the entry form.
/// Shared by every provider.
struct TokenSection: View {
    let hasToken: Bool
    let maskedToken: String?
    let status: TokenStatus
    @Binding var isEditing: Bool
    /// Set when the keychain refuses a change; shown by the owner of the section.
    @Binding var failure: String?
    let onSave: (String) async throws -> Void
    let onDelete: () async throws -> Void

    @Environment(\.strings) private var strings
    @State private var draft = ""
    @State private var isSaving = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isEditing {
                entryForm
            } else if hasToken, let maskedToken {
                LabeledContent {
                    HStack {
                        Button("Replace") { beginEditing() }
                        Button("Delete", role: .destructive) { Task { await delete() } }
                    }
                } label: {
                    Text(maskedToken)
                        .fontDesign(.monospaced)
                }
            } else {
                LabeledContent {
                    Button("Add") { beginEditing() }
                } label: {
                    Text("Token is not set")
                        .foregroundStyle(.secondary)
                }
            }
            TokenStatusLabel(status: status)
        }
    }

    /// The field is masked too: the token is never shown in full, not even while it is typed in.
    private var entryForm: some View {
        VStack(alignment: .leading, spacing: 8) {
            SecureField("New token", text: $draft)
                .onSubmit { Task { await save() } }
            HStack {
                Button("Paste") {
                    if let text = clipboardText { draft = text }
                }
                .disabled(clipboardText == nil)
                Spacer()
                Button("Cancel") { isEditing = false }
                Button("Save") { Task { await save() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(isSaving || TokenSection.trimmed(draft).isEmpty)
            }
        }
    }

    private var clipboardText: String? {
        NSPasteboard.general.string(forType: .string)
    }

    private func beginEditing() {
        draft = ""
        isEditing = true
    }

    private func save() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await onSave(draft)
            isEditing = false
        } catch {
            failure = failureText(error)
        }
    }

    private func delete() async {
        do {
            try await onDelete()
        } catch {
            failure = failureText(error)
        }
    }

    /// The failures of the token store in the strings of the interface language; anything else as the system words it.
    private func failureText(_ error: Error) -> String {
        (error as? TokenStore.Failure)?.message(bundle: strings) ?? error.localizedDescription
    }

    /// Spaces and line breaks at the edges are dropped, as they often come with a copy-paste.
    private static func trimmed(_ token: String) -> String {
        token.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Result of the last token check.
private struct TokenStatusLabel: View {
    @Environment(\.strings) private var strings
    let status: TokenStatus

    var body: some View {
        switch status {
        case .notSet:
            // The row above already says it.
            EmptyView()
        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Checking…")
            }
            .foregroundStyle(.secondary)
        case .accepted(let planLevel):
            Label(
                String(format: String(localized: "Token accepted, plan %@", bundle: strings), planLevel.localizedCapitalized),
                systemImage: "checkmark.circle"
            )
            .foregroundStyle(.green)
        case .failed(let error):
            Label(error.message(bundle: strings), systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
        }
    }
}
