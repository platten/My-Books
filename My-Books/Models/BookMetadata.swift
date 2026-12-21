import Foundation

struct BookMetadata: Sendable, Equatable {
    var isbn: String
    let title: String
    let author: String
    let coverURL: URL?
    let description: String?
    let subjects: [String]
    let firstPublishYear: Int?
    let averageRating: Double?
    let ratingsCount: Int?
    let source: String

    init(
        isbn: String,
        title: String,
        author: String,
        coverURL: URL? = nil,
        description: String? = nil,
        subjects: [String] = [],
        firstPublishYear: Int? = nil,
        averageRating: Double? = nil,
        ratingsCount: Int? = nil,
        source: String
    ) {
        self.isbn = isbn
        self.title = title
        self.author = author
        self.coverURL = coverURL
        self.description = description
        self.subjects = subjects
        self.firstPublishYear = firstPublishYear
        self.averageRating = averageRating
        self.ratingsCount = ratingsCount
        self.source = source
    }
}
