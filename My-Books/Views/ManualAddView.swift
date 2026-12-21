import SwiftUI

/// Manual entry for Owned / Interested in lists, without a camera.
/// - ISBN mode: validates and looks the book up by ISBN (existing lookup).
/// - Title & author mode: searches Google Books (Open Library fallback)
///   and lets the user pick the matching edition.
struct ManualAddView: View {
    let status: LibraryStatus

    @Environment(\.dismiss) private var dismiss
    @Environment(\.metadataService) private var metadataService

    private enum Mode: Hashable { case isbn, titleAuthor }
    private enum Phase {
        case form
        case isbnLookup(String)
        case searching
        case results([BookMetadata])
        case confirm(BookMetadata)
        case error(String)
    }

    @State private var mode: Mode = .isbn
    @State private var phase: Phase = .form
    @State private var isbnInput = ""
    @State private var titleInput = ""
    @State private var authorInput = ""
    @State private var formError: String?

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .form:
                    form
                case .isbnLookup(let isbn):
                    ScanDestinationView(isbn: isbn, status: status)
                case .searching:
                    ProgressView("Searching Google Books…")
                case .results(let results):
                    resultsList(results)
                case .confirm(let metadata):
                    AddBookConfirmationView(metadata: metadata, status: status)
                case .error(let message):
                    ContentUnavailableView("Search failed",
                        systemImage: "exclamationmark.triangle",
                        description: Text(message))
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Try again") { phase = .form }
                            }
                        }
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
    }

    private var form: some View {
        Form {
            Picker("Search by", selection: $mode) {
                Text("ISBN").tag(Mode.isbn)
                Text("Title & author").tag(Mode.titleAuthor)
            }
            .pickerStyle(.segmented)

            if mode == .isbn {
                Section("ISBN") {
                    TextField("978-0-441-17271-9", text: $isbnInput)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Button("Look up") { lookUpISBN() }
                        .buttonStyle(.glassProminent)
                }
            } else {
                Section("Title & author") {
                    TextField("Dune", text: $titleInput)
                        .autocorrectionDisabled()
                    TextField("Frank Herbert (optional)", text: $authorInput)
                        .autocorrectionDisabled()
                    Button("Search Google Books") { search() }
                        .buttonStyle(.glassProminent)
                        .disabled(titleInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            if let formError {
                Section {
                    Label(formError, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func resultsList(_ results: [BookMetadata]) -> some View {
        Group {
            if results.isEmpty {
                ContentUnavailableView("No matches found",
                    systemImage: "magnifyingglass",
                    description: Text("Try a different title or author spelling."))
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("New search") { phase = .form }
                        }
                    }
            } else {
                List(results) { result in
                    Button {
                        phase = .confirm(result)
                    } label: {
                        resultRow(result)
                    }
                    .buttonStyle(.plain)
                }
                .navigationTitle("Matches")
            }
        }
    }

    private func resultRow(_ result: BookMetadata) -> some View {
        HStack(spacing: 12) {
            if let coverURL = result.coverURL {
                AsyncImage(url: coverURL) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Image(systemName: "book")
                        .foregroundStyle(.secondary)
                }
                .frame(width: 40, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(result.title).font(.headline)
                Text(result.author).foregroundStyle(.secondary)
                Text([result.firstPublishYear.map(String.init), result.source]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    private func lookUpISBN() {
        guard let normalized = ISBNValidator.normalize(isbnInput) else {
            formError = "Enter a valid ISBN-10 or ISBN-13."
            return
        }
        formError = nil
        phase = .isbnLookup(normalized)
    }

    private func search() {
        let title = titleInput.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        let author = authorInput.trimmingCharacters(in: .whitespaces)
        phase = .searching
        Task {
            do {
                var results = try await metadataService.search(
                    title: title,
                    author: author.isEmpty ? nil : author
                )
                // Enrichment of ISBNs can fail transiently under rate
                // limiting; one retry usually lands it.
                if !results.isEmpty, results.allSatisfy({ $0.isbn.isEmpty }) {
                    try? await Task.sleep(for: .seconds(2))
                    if let retried = try? await metadataService.search(
                        title: title,
                        author: author.isEmpty ? nil : author
                    ), retried.contains(where: { !$0.isbn.isEmpty }) {
                        results = retried
                    }
                }
                phase = .results(results)
            } catch {
                phase = .error((error as? LocalizedError)?.errorDescription
                    ?? error.localizedDescription)
            }
        }
    }
}

extension BookMetadata: Identifiable {
    var id: String { isbn.isEmpty ? "\(title)|\(author)" : isbn }
}
