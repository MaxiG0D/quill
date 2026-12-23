import Foundation

/// What search keeps ready about one thread, folded once so typing never refolds it.
struct SearchIndex {
    struct Entry {
        let signature: Int
        let subject: String
        let people: String
        let senders: String
        let recipients: String
        let files: String
        let bodies: [String]
        let previews: [String]
    }

    private var entries: [MailThread.ID: Entry] = [:]

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    mutating func entry(for thread: MailThread) -> Entry {
        var hasher = Hasher()
        hasher.combine(thread.subject)
        hasher.combine(thread.messages.count)
        hasher.combine(thread.messages.last?.id)
        hasher.combine(thread.isPartial)
        hasher.combine(thread.messages.last?.body.count)
        let signature = hasher.finalize()
        if let kept = entries[thread.id], kept.signature == signature {
            return kept
        }
        let previews = thread.messages.map(\.preview)
        let senders = thread.messages.map { Self.fold("\($0.sender.name) \($0.sender.email)") }
        let recipients = thread.messages.flatMap { $0.to + $0.cc }.map { Self.fold("\($0.name) \($0.email)") }
        let entry = Entry(
            signature: signature,
            subject: Self.fold(thread.subject),
            people: Self.fold(thread.messages.map(\.sender.displayName).joined(separator: " ")),
            senders: senders.joined(separator: " "),
            recipients: recipients.joined(separator: " "),
            files: Self.fold(thread.attachments.map(\.filename).joined(separator: " ")),
            bodies: previews.map(Self.fold),
            previews: previews
        )
        entries[thread.id] = entry
        return entry
    }

    /// Forgets threads that are no longer in the mailbox.
    mutating func keep(only threads: [MailThread]) {
        guard entries.count > threads.count + 200 else { return }
        let ids = Set(threads.map(\.id))
        entries = entries.filter { ids.contains($0.key) }
    }
}

enum MailSearch {
    /// Threads matching every word of the query: sender and subject matches first, words that
    /// start with what was typed ahead of mid-word hits, then newest first. Trash is left out.
    static func results(for query: String, in threads: [MailThread]) -> [SearchResult] {
        var index = SearchIndex()
        return results(for: query, in: threads, index: &index)
    }

    static func results(for raw: String, in threads: [MailThread], index: inout SearchIndex) -> [SearchResult] {
        let query = SearchQuery(raw)
        guard !query.isEmpty else { return [] }
        let terms = query.terms.map(SearchIndex.fold)
        let highlights = query.highlights.map(SearchIndex.fold)
        let from = query.from.map(SearchIndex.fold)
        let to = query.to.map(SearchIndex.fold)
        let subjects = query.subject.map(SearchIndex.fold)

        var found: [SearchResult] = []
        for thread in threads where thread.folder != .trash {
            if query.isUnread && !thread.isUnread { continue }
            if query.isStarred && !thread.isStarred { continue }
            // A summary-only thread has no attachment list yet. Gmail already applied `has:attachment` to it.
            if query.hasAttachment && !thread.isPartial && !thread.hasAttachments { continue }

            let entry = index.entry(for: thread)
            if from.contains(where: { !entry.senders.contains($0) }) { continue }
            if to.contains(where: { !entry.recipients.contains($0) }) { continue }
            if subjects.contains(where: { !entry.subject.contains($0) }) { continue }

            var rank = 3
            var matchesAll = true
            for term in terms {
                guard let tier = tier(of: term, in: entry) else {
                    matchesAll = false
                    break
                }
                rank = min(rank, tier)
            }
            guard matchesAll else { continue }

            // Prefer the newest message that mentions the query for the excerpt.
            let at = entry.bodies.lastIndex { body in highlights.contains { body.contains($0) } }
            let body = at.map { entry.previews[$0] } ?? thread.preview
            found.append(SearchResult(thread: thread, excerpt: TextMatcher.excerpt(of: body, around: raw), rank: rank))
        }
        index.keep(only: threads)
        return found.sorted(by: SearchResult.isOrderedBefore)
    }

    /// 3 for a word that starts a sender or subject word, 2 inside one, 1 for files and text.
    private static func tier(of term: String, in entry: SearchIndex.Entry) -> Int? {
        let head = max(
            position(of: term, in: entry.subject),
            position(of: term, in: entry.people),
            position(of: term, in: entry.senders)
        )
        if head > 0 { return head == 2 ? 3 : 2 }
        if entry.files.contains(term) { return 1 }
        return entry.bodies.contains { $0.contains(term) } ? 1 : nil
    }

    /// 2 when a word starts with `term`, 1 when it appears inside a word, 0 when it is absent.
    private static func position(of term: String, in text: String) -> Int {
        var best = 0
        var start = text.startIndex
        while let range = text.range(of: term, range: start..<text.endIndex) {
            if range.lowerBound == text.startIndex {
                return 2
            }
            let before = text[text.index(before: range.lowerBound)]
            if !before.isLetter && !before.isNumber {
                return 2
            }
            best = 1
            start = range.upperBound
        }
        return best
    }
}
