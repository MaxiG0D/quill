import Foundation

/// What a person typed into search: plain words plus Gmail-style operators.
///
/// `from:`, `to:`, `subject:`, `has:attachment`, `is:unread` and `is:starred` are understood on the
/// device. Quotes keep a phrase together. Other Gmail operators (`label:`, `before:`, ...) are left
/// for Gmail, which receives the query as typed.
struct SearchQuery: Sendable, Equatable {
    var terms: [String] = []
    var from: [String] = []
    var to: [String] = []
    var subject: [String] = []
    var hasAttachment = false
    var isUnread = false
    var isStarred = false

    private static let gmailOnly: Set<String> = [
        "in", "label", "category", "before", "after", "older", "newer", "older_than", "newer_than",
        "larger", "smaller", "size", "filename", "cc", "bcc", "is", "has", "list", "deliveredto", "rfc822msgid",
    ]

    init(_ raw: String) {
        for token in Self.tokens(in: raw) {
            let parts = token.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[1].isEmpty else {
                terms.append(token)
                continue
            }
            let key = parts[0].lowercased()
            let value = String(parts[1])
            switch (key, value.lowercased()) {
            case ("from", _): from.append(value)
            case ("to", _): to.append(value)
            case ("subject", _): subject.append(value)
            case ("has", "attachment"): hasAttachment = true
            case ("is", "unread"): isUnread = true
            case ("is", "starred"): isStarred = true
            case _ where Self.gmailOnly.contains(key): break
            default: terms.append(token)
            }
        }
    }

    /// True when nothing in the query narrows the search, so there is nothing to look for.
    var isEmpty: Bool {
        terms.isEmpty && from.isEmpty && to.isEmpty && subject.isEmpty && !hasAttachment && !isUnread && !isStarred
    }

    /// Every word worth marking in a result.
    var highlights: [String] {
        terms + from + to + subject
    }

    /// The query as Gmail should see it, with the active quick filter folded in.
    func gmailQuery(_ raw: String, filter: InboxFilter) -> String {
        let extra: String? =
            switch filter {
            case .all: nil
            case .unread: "is:unread"
            case .starred: "is:starred"
            case .attachments: "has:attachment"
            }
        return [raw.trimmingCharacters(in: .whitespacesAndNewlines), extra].compactMap { $0 }.joined(separator: " ")
    }

    private static func tokens(in raw: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var isQuoted = false
        for character in raw {
            if character == "\"" {
                isQuoted.toggle()
            } else if character.isWhitespace, !isQuoted {
                if !current.isEmpty { tokens.append(current) }
                current = ""
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }
}
