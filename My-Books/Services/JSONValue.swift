import Foundation

/// Small, defensive helpers over JSONSerialization so malformed or missing
/// fields from either metadata provider degrade gracefully instead of failing
/// the whole lookup.
enum JSONValue {
    static func object(_ data: Data) throws -> [String: Any] {
        guard let parsed = try? JSONSerialization.jsonObject(with: data),
              let dictionary = parsed as? [String: Any] else {
            throw MetadataError.invalidResponse
        }
        return dictionary
    }

    static func string(_ value: Any?) -> String? {
        if let string = value as? String, !string.isEmpty { return string }
        // Open Library sometimes returns description as {"value": "..."}.
        if let dictionary = value as? [String: Any], let string = dictionary["value"] as? String {
            return string
        }
        return nil
    }

    static func strings(_ value: Any?) -> [String] {
        guard let array = value as? [Any] else { return [] }
        return array.compactMap {
            if let string = $0 as? String { return string }
            // Open Library returns subjects as [{"name": "..."}, ...].
            if let dictionary = $0 as? [String: Any] { return dictionary["name"] as? String }
            return nil
        }.filter { !$0.isEmpty }
    }

    static func url(_ value: Any?) -> URL? {
        guard let string = value as? String, !string.isEmpty else { return nil }
        return URL(string: string)
    }

    static func int(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String, let number = Int(string) { return number }
        return nil
    }

    static func double(_ value: Any?) -> Double? {
        (value as? NSNumber)?.doubleValue
    }

    static func year(from string: String?) -> Int? {
        guard let string else { return nil }
        return Int(string.prefix(4))
    }
}
