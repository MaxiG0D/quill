import Foundation
import Testing
@testable import QuillKit

struct LogicTests {
    @Test func inboxGroupsIntoTheSectionsTheMockupShows() {
        let inbox = Fixture.snapshot.threads.filter { $0.belongs(to: .mailbox(.inbox), at: Fixture.now) }
        let sections = ThreadSection.sections(for: inbox, now: Fixture.now, calendar: Fixture.calendar)

        #expect(sections.map(\.kind) == [.pinned, .today, .yesterday, .thisWeek])
        #expect(sections[0].threads.map(\.id) == ["lease-renewal"])
        #expect(sections[1].threads.map(\.id) == ["dental", "library"])
        #expect(sections[2].threads.map(\.id) == ["hike", "thanksgiving"])
        #expect(sections[3].threads.map(\.id) == ["photos", "water"])
    }

    @Test func pinnedThreadsFallIntoDatedSectionsOutsideTheInbox() {
        let threads = Fixture.snapshot.threads.filter { $0.id == "lease-renewal" }
        let sections = ThreadSection.sections(for: threads, now: Fixture.now, calendar: Fixture.calendar, pinsFirst: false)
        #expect(sections.map(\.kind) == [.today])
    }

    @Test func shortTimestampsFollowTheAgeOfTheMessage() {
        let stamp = MailTimestamp(now: Fixture.now, calendar: Fixture.calendar, locale: Locale(identifier: "en_US"))
        // Times use a narrow no-break space before AM and PM.
        let plain = { (date: Date) in stamp.short(date).replacing("\u{202F}", with: " ") }

        #expect(plain(Fixture.date(daysAgo: 0, hour: 9, minute: 12)) == "9:12 AM")
        #expect(plain(Fixture.date(daysAgo: 1, hour: 18, minute: 4)) == "6:04 PM")
        #expect(plain(Fixture.date(daysAgo: 3, hour: 9)) == "Mon")
        #expect(plain(Fixture.date(daysAgo: 16, hour: 9)) == "Oct 28")
        #expect(plain(Fixture.date(daysAgo: 91, hour: 9)) == "8/14/25")
    }

    @Test func longTimestampsNameTodayAndYesterday() {
        let stamp = MailTimestamp(now: Fixture.now, calendar: Fixture.calendar, locale: Locale(identifier: "en_US"))
        let plain = { (date: Date) in stamp.long(date).replacing("\u{202F}", with: " ") }

        #expect(plain(Fixture.date(daysAgo: 0, hour: 9, minute: 12)) == "Today, 9:12 AM")
        #expect(plain(Fixture.date(daysAgo: 1, hour: 18, minute: 4)) == "Yesterday, 6:04 PM")
        #expect(plain(Fixture.date(daysAgo: 16, hour: 15, minute: 20)) == "Oct 28, 3:20 PM")
    }

    @Test func matcherFindsEveryWordIgnoringCaseAndAccents() {
        let text = "Lease renewal for the café lease"
        let ranges = TextMatcher.ranges(of: "LEASE cafe", in: text)
        #expect(ranges.map { String(text[$0]) } == ["Lease", "café", "lease"])
    }

    @Test func matcherMergesOverlappingMatches() {
        let text = "release"
        let ranges = TextMatcher.ranges(of: "lease release", in: text)
        #expect(ranges.map { String(text[$0]) } == ["release"])
    }

    @Test func matcherNeedsEveryWord() {
        #expect(TextMatcher.matches("lease scan", in: "Signed lease scan"))
        #expect(!TextMatcher.matches("lease invoice", in: "Signed lease scan"))
        #expect(!TextMatcher.matches("   ", in: "Signed lease scan"))
    }

    @Test func excerptKeepsALateMatchInView() {
        let text = "Your old place is ready and the paperwork says the lease ends the same day."
        let excerpt = TextMatcher.excerpt(of: text, around: "lease")
        #expect(excerpt.hasPrefix("…"))
        #expect(excerpt.contains("lease ends"))
        #expect(TextMatcher.excerpt(of: "Lease first", around: "lease") == "Lease first")
    }

    @Test func searchReturnsTheMockupResultsBestFirstThenNewest() {
        let results = MailSearch.results(for: "lease", in: Fixture.snapshot.threads)
        #expect(Set(results.map(\.id)) == [
            "lease-renewal", "lease-questions", "lease-scan", "lease-unit", "lease-draft", "movers"
        ])
        #expect(results.sorted(by: SearchResult.isOrderedBefore).map(\.id) == results.map(\.id))
    }

    @Test func searchRanksSubjectAndWordStartsFirst() {
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        func thread(_ id: String, subject: String, body: String, age: Double) -> MailThread {
            MailThread(
                id: id,
                subject: subject,
                messages: [Message(sender: Contact(name: "Sam", email: "sam@example.com"), date: day.addingTimeInterval(-age), body: body)]
            )
        }
        let threads = [
            thread("body", subject: "Hello", body: "the invoice is attached", age: 0),
            thread("inside", subject: "Reinvoiced", body: "-", age: 10),
            thread("subject", subject: "Invoice 42", body: "-", age: 20),
        ]
        #expect(MailSearch.results(for: "inv", in: threads).map(\.id) == ["subject", "inside", "body"])
    }

    @Test func searchUnderstandsGmailOperators() {
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let amazon = MailThread(id: "a", subject: "Your order", messages: [
            Message(sender: Contact(name: "Amazon", email: "orders@amazon.com"), date: day, body: "Shipped"),
        ], isUnread: true)
        let friend = MailThread(id: "f", subject: "Order of events", messages: [
            Message(sender: Contact(name: "Sam", email: "sam@example.com"), date: day, body: "Dinner"),
        ])
        let threads = [amazon, friend]
        #expect(MailSearch.results(for: "from:amazon", in: threads).map(\.id) == ["a"])
        #expect(MailSearch.results(for: "order is:unread", in: threads).map(\.id) == ["a"])
        #expect(MailSearch.results(for: "subject:events", in: threads).map(\.id) == ["f"])
        #expect(MailSearch.results(for: "\"order of\"", in: threads).map(\.id) == ["f"])
        #expect(MailSearch.results(for: "has:attachment", in: threads).isEmpty)
        #expect(MailSearch.results(for: "from:", in: threads).isEmpty)
        let query = SearchQuery("from:amazon has:attachment label:work")
        #expect(query.from == ["amazon"] && query.hasAttachment && query.terms.isEmpty)
        #expect(query.gmailQuery("a b", filter: .unread) == "a b is:unread")
    }

    @Test func searchSkipsTrashAndEmptyQueries() {
        var threads = Fixture.snapshot.threads
        for index in threads.indices where threads[index].id == "movers" {
            threads[index].folder = .trash
        }
        #expect(!MailSearch.results(for: "lease", in: threads).map(\.id).contains("movers"))
        #expect(MailSearch.results(for: "  ", in: threads).isEmpty)
    }

    @Test func snoozeOptionsLandOnSensibleTimes() {
        let calendar = Fixture.calendar
        let tomorrow = SnoozeOption.tomorrow.date(from: Fixture.now, calendar: calendar)
        #expect(calendar.component(.hour, from: tomorrow) == 8)
        #expect(calendar.dateComponents([.day], from: calendar.startOfDay(for: Fixture.now), to: tomorrow).day == 1)
        #expect(SnoozeOption.laterToday.date(from: Fixture.now, calendar: calendar) == Fixture.now.addingTimeInterval(3 * 3600))
    }
}

struct SignInCodeTests {
    @Test(arguments: [
        ("Your verification code is 482913", "482913"),
        ("482 913 is your Quill code", "482913"),
        ("Use 1234 as your one-time passcode", "1234"),
        ("Login code: 48291356. Do not share it.", "48291356"),
        ("Security code 482-913 expires in 10 minutes", "482913"),
        ("Your tracking number is 123456789012 and your code is 5521", "5521"),
        ("Code de vérification : 482913", "482913"),
        ("Votre code de sécurité est 4829 1356", "48291356")
    ])
    func findsTheCode(text: String, digits: String) {
        #expect(SignInCode.find(in: text)?.digits == digits)
    }

    @Test(arguments: [
        "Your code is 2024",
        "Order number 482913 has shipped",
        "Invoice #482913 is due. Pay your account within 30 days",
        "Total $482913 charged to your card",
        "Call 555-1234 to verify your visit",
        "Your package arrives 2024-11-17",
        "Welcome to Quill",
        "Keep track of your Google Account data. Security notice. © 2026 Google LLC, 1600 Amphitheatre Parkway, Mountain View, CA 94043 USA",
        "Purchase receipt. Authorization code: CU4WAS. OPUS card 329 323 7775. Payment via Apple Pay #### #### #### 7550"
    ])
    func ignoresEverythingElse(text: String) {
        #expect(SignInCode.find(in: text) == nil)
    }

    @Test func showsCodesInGroups() {
        #expect(SignInCode(digits: "482913").display == "482 913")
        #expect(SignInCode(digits: "48291356").display == "4829 1356")
        #expect(SignInCode(digits: "1234").display == "1234")
    }
}

@Suite("LinkedText")
struct LinkedTextTests {
    @Test func linksAddressesAndLeavesTheRest() {
        let text = LinkedText.make("Visit https://example.com/a?b=1 or mail me@example.com now")
        let urls = text.runs.compactMap(\.link).map(\.absoluteString)
        #expect(urls.contains("https://example.com/a?b=1"))
        #expect(urls.contains("mailto:me@example.com"))
        #expect(String(text.characters) == "Visit https://example.com/a?b=1 or mail me@example.com now")
    }
}
