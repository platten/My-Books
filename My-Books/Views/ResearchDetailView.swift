import SwiftUI

struct ResearchDetailView: View {
    let isbn: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.metadataService) private var metadataService

    @State private var metadata: BookMetadata?
    @State private var loadError: String?
    @State private var showGoodreads = false

    private var goodreadsURL: URL? { GoodreadsLink.url(forISBN: isbn) }

    var body: some View {
        NavigationStack {
            Group {
                if let metadata {
                    detail(metadata)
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
            .navigationTitle("Research")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                if goodreadsURL != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Goodreads") { showGoodreads = true }
                    }
                }
            }
            .sheet(isPresented: $showGoodreads) {
                if let goodreadsURL {
                    GoodreadsWebView(url: goodreadsURL)
                        .ignoresSafeArea()
                }
            }
        }
        .task(id: isbn) { await load() }
    }

    private func detail(_ metadata: BookMetadata) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let coverURL = metadata.coverURL {
                    AsyncImage(url: coverURL) { image in
                        image.resizable().aspectRatio(contentMode: .fit)
                    } placeholder: {
                        ProgressView()
                    }
                    .frame(width: 140, height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                Text(metadata.title).font(.title.bold())
                Text(metadata.author).font(.title3).foregroundStyle(.secondary)
                if let rating = metadata.averageRating {
                    Text("★ \(String(format: "%.1f", rating))\(metadata.ratingsCount.map { " · \($0.formatted()) ratings" } ?? "")")
                        .font(.headline)
                }
                if let description = metadata.description {
                    Text(description)
                }
                if !metadata.subjects.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: 8) {
                        ForEach(metadata.subjects, id: \.self) { subject in
                            Text(subject)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Color.secondary.opacity(0.12))
                                .clipShape(Capsule())
                                .font(.subheadline)
                        }
                    }
                }
                Text("ISBN \(metadata.isbn)\(metadata.firstPublishYear.map { " · First published \($0)" } ?? "") · via \(metadata.source)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                if goodreadsURL != nil {
                    Button("View on Goodreads") { showGoodreads = true }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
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
}

