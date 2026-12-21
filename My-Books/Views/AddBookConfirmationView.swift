import SwiftData
import SwiftUI

/// Confirmation card shown before inserting a book found by scan or manual
/// search. Handles duplicate detection: same ISBN in the target list is a
/// notice, in the other list offers a move instead of a duplicate.
struct AddBookConfirmationView: View {
    let metadata: BookMetadata
    let status: LibraryStatus

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var duplicateAlert: String?
    @State private var pendingMove: Book?

    var body: some View {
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
                Text(metadata.isbn.isEmpty
                    ? "via \(metadata.source)"
                    : "ISBN \(metadata.isbn) · via \(metadata.source)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Button("Add to \(status.displayName)") { add() }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
            }
            .padding()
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

    private func add() {
        let isbn = metadata.isbn
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.isbn == isbn })
        descriptor.fetchLimit = 1
        let existing = (try? modelContext.fetch(descriptor)) ?? []
        switch LibraryDestination.decision(existing: existing, isbn: metadata.isbn, target: status) {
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
