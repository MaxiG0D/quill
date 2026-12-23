/// A thread that matched a search, with the line of text to show for it.
struct SearchResult: Identifiable, Hashable, Sendable {
    let thread: MailThread
    let excerpt: String
    /// 3 for a word that starts a sender or subject word, 2 inside one, 1 for any other text.
    var rank = 1

    var id: MailThread.ID { thread.id }

    /// Better matches first, then the newest.
    static func isOrderedBefore(_ a: SearchResult, _ b: SearchResult) -> Bool {
        if a.rank != b.rank { return a.rank > b.rank }
        return a.thread.date > b.thread.date
    }
}
