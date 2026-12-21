import SwiftUI

struct BookRowView: View {
    let book: Book

    var body: some View {
        HStack(spacing: 12) {
            if let coverURL = book.coverURL {
                AsyncImage(url: coverURL) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Image(systemName: "book")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(width: 44, height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Image(systemName: "book")
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 62)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(book.title).font(.headline)
                Text(book.author).foregroundStyle(.secondary)
                Text("ISBN \(book.isbn)").font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .padding(12)
        .glassEffect(in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title) by \(book.author), ISBN \(book.isbn)")
    }
}
