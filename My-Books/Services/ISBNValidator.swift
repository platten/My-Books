import Foundation

enum ISBNValidator {
    /// Normalizes a scanned ISBN: strips hyphens/spaces, validates the check
    /// digit, and returns the ISBN-13 form, or `nil` if invalid.
    static func normalize(_ raw: String) -> String? {
        let cleaned = raw.uppercased()
            .filter { $0.isLetter || $0.isNumber }
        switch cleaned.count {
        case 10:
            guard isValidISBN10(cleaned), let isbn13 = isbn10ToISBN13(cleaned) else { return nil }
            return isValidISBN13(isbn13) ? isbn13 : nil
        case 13:
            return isValidISBN13(cleaned) ? cleaned : nil
        default:
            return nil
        }
    }

    static func isValidISBN10(_ value: String) -> Bool {
        guard value.count == 10 else { return false }
        var sum = 0
        for (index, character) in value.enumerated() {
            let digit: Int
            if character == "X" {
                guard index == 9 else { return false }
                digit = 10
            } else if let number = character.wholeNumberValue {
                digit = number
            } else {
                return false
            }
            sum += (10 - index) * digit
        }
        return sum % 11 == 0
    }

    static func isValidISBN13(_ value: String) -> Bool {
        guard value.count == 13, value.allSatisfy(\.isNumber) else { return false }
        var sum = 0
        for (index, character) in value.enumerated() {
            guard let digit = character.wholeNumberValue else { return false }
            sum += (index % 2 == 0 ? 1 : 3) * digit
        }
        return sum % 10 == 0
    }

    static func isbn10ToISBN13(_ isbn10: String) -> String? {
        guard isbn10.count == 10 else { return nil }
        let core = "978" + String(isbn10.prefix(9))
        guard core.count == 12, core.allSatisfy(\.isNumber) else { return nil }
        var sum = 0
        for (index, character) in core.enumerated() {
            guard let digit = character.wholeNumberValue else { return nil }
            sum += (index % 2 == 0 ? 1 : 3) * digit
        }
        let checkDigit = (10 - (sum % 10)) % 10
        return core + String(checkDigit)
    }
}
