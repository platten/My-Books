import SwiftData
import SwiftUI

struct ScanDestinationView: View {
    let isbn: String
    let status: LibraryStatus

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.metadataService) private var metadataService

    @State private var metadata: BookMetadata?
    @State private var loadError: String?
    @State private var duplicateAlert: String?
    @State private var pendingMove: Book?

    var body: some View {
        NavigationStack {
            Group {
                if let metadata {
                    confirmation(metadata)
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
            .alert("Already in your library", isPresented: Binding(
                get: { duplicateAlert != nil },
                set: { if !$0 { duplicateAlert = nil } }
            )) {
                Button("OK", role: .cancel) { duplicateAlert = nil }
            } message: {
                Text(duplicateAlert ?? "")
            }
            .confirmationDialog("Move this book?", isPresented: Binding(
                get: { pendingMove != nil },
                set: { if !$0 { pendingMove = nil } }
            )) {
                Button("Move to \(status.displayName)") {
                    if let book = pendingMove {
                        book.status = status
                        try? modelContext.save()
                    }
                    pendingMove = nil
                    dismiss()
                }
                Button("Cancel", role: .cancel) { pendingMove = nil }
            } message: {
                Text("It's currently in your \(pendingMove.map { $0.status.displayName.lowercased() } ?? "other") list.")
            }
        }
        .task(id: isbn) { await load() }
    }

    private func confirmation(_ metadata: BookMetadata) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                if let coverURL = metadata.coverURL {
                    AsyncImage(url: coverURL) { image in
                        image.resizable().aspectRatio(contentMode: .fit)
                    } placeholder: {
                        ProgressView()
                    }
                    .frame(width: 140, height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    Image(systemName: "book")
                        .font(.system(size: 56))
                        .foregroundStyle(.secondary)
                        .frame(height: 210)
                }
                Text(metadata.title)
                    .font(.title.bold())
                    .multilineTextAlignment(.center)
                Text(metadata.author)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Text("ISBN \(metadata.isbn) · via \(metadata.source)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Button("Add to \(status.displayName)") {
                    add(metadata)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
            }
            .padding()
        }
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

    private func add(_ metadata: BookMetadata) {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.isbn == isbn })
        descriptor.fetchLimit = 1
        let existing = (try? modelContext.fetch(descriptor)) ?? []
        switch LibraryDestination.decision(existing: existing, isbn: isbn, target: status) {
        case .insert:
            modelContext.insert(Book(
                isbn: metadata.isbn,
                title: metadata.title,
                author: metadata.author,
                coverURL: metadata.coverURL,
                status: status,
                source: metadata.source
            ))
            try? modelContext.save()
            dismiss()
        case .alreadyInTarget:
            duplicateAlert = "This book is already in your \(status.displayName.lowercased()) list."
        case .move:
            pendingMove = existing.first
        }
    }
}
