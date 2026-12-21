import SwiftData
import SwiftUI

struct BookListView: View {
    let status: LibraryStatus

    @Query(sort: \Book.title) private var allBooks: [Book]
    @State private var pendingDelete: Book?
    @State private var selectedISBN: SelectedISBN?
    @State private var showManualAdd = false

    private var books: [Book] {
        allBooks.filter { $0.status == status }
    }

    var body: some View {
        NavigationStack {
            Group {
                if books.isEmpty {
                    ContentUnavailableView(
                        status.displayName,
                        systemImage: status == .owned ? "books.vertical" : "bookmark",
                        description: Text("No books here yet. Tap the camera and scan an ISBN to add one.")
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(books) { book in
                                Button {
                                    selectedISBN = SelectedISBN(value: book.isbn)
                                } label: {
                                    BookRowView(book: book)
                                }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .trailing) {
                                    Button("Delete", role: .destructive) {
                                        pendingDelete = book
                                    }
                                }
                            }
                        }
                        .padding(14)
                    }
                }
            }
            .navigationTitle(status.displayName)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Manually", systemImage: "square.and.pencil") {
                        showManualAdd = true
                    }
                }
            }
            .sheet(isPresented: $showManualAdd) {
                ManualAddView(status: status)
            }
            .sheet(item: $selectedISBN) { item in
            if let url = GoodreadsLink.url(forISBN: item.value) {
                GoodreadsWebView(url: url)
                    .ignoresSafeArea()
            } else {
                ContentUnavailableView("No Goodreads page", systemImage: "book.closed",
                    description: Text("That ISBN isn't valid, so no Goodreads search can be opened."))
            }
        }
        }
        .confirmationDialog("Remove \(pendingDelete?.title ?? "this book")?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )) {
            Button("Remove", role: .destructive) {
                if let book = pendingDelete { delete(book) }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("This removes it from your \(status.displayName.lowercased()) list.")
        }
    }

    @Environment(\.modelContext) private var modelContext

    private func delete(_ book: Book) {
        modelContext.delete(book)
        try? modelContext.save()
    }
}

private struct SelectedISBN: Identifiable {
    let value: String
    var id: String { value }
}
