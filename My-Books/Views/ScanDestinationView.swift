import SwiftUI

/// Shown after a successful ISBN scan: looks the book up and hands off to
/// the shared confirmation view.
struct ScanDestinationView: View {
    let isbn: String
    let status: LibraryStatus

    @Environment(\.dismiss) private var dismiss
    @Environment(\.metadataService) private var metadataService

    @State private var metadata: BookMetadata?
    @State private var loadError: String?

    var body: some View {
        NavigationStack {
            Group {
                if let metadata {
                    AddBookConfirmationView(metadata: metadata, status: status)
                } else if let loadError {
                    ContentUnavailableView("Couldn't find that book",
                        systemImage: "book.closed",
                        description: Text(loadError))
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Retry") { Task { await load() } }
                            }
                        }
                } else {
                    ProgressView("Looking up \(isbn)…")
                }
            }
            .navigationTitle("Add to \(status.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .task(id: isbn) { await load() }
    }

    private func load() async {
        do {
            metadata = try await metadataService.metadata(forISBN: isbn)
            loadError = nil
        } catch {
            metadata = nil
            loadError = (error as? LocalizedError)?.errorDescription
                ?? error.localizedDescription
        }
    }
}
