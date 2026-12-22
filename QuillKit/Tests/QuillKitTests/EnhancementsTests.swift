import Foundation
import Testing
@testable import QuillKit

@MainActor
struct EnhancementsTests {
    @Test func picturesAreFetchedOverHTTPSWithAScheme() {
        let html = #"<img src="http://a.example/x.png"><img width=1 src='//b.example/y.png'><td style="background:url(http://c.example/z.png)"></td><a href="http://d.example">d</a>"#
        let secured = HTMLDocument.securePictures(in: html)
        #expect(secured.contains(#"src="https://a.example/x.png""#))
        #expect(secured.contains("src='https://b.example/y.png'"))
        #expect(secured.contains("url(https://c.example/z.png)"))
        #expect(secured.contains(#"href="http://d.example""#))
    }

    @Test func inlineCIDImagesAreInlinedOrExtracted() throws {
        let pngData = Data([0x89, 0x50, 0x4E, 0x47])
        let html = #"<p>Logo: <img src="cid:logo@example"></p><p>Hero: <img src="cid:hero@example"></p>"#
        let json = """
        {
          "mimeType": "multipart/related",
          "parts": [
            {
              "mimeType": "text/html",
              "body": { "size": \(html.utf8.count), "data": "\(GmailFixture.base64URL(html))" }
            },
            {
              "mimeType": "image/png",
              "headers": [{ "name": "Content-ID", "value": "<logo@example>" }],
              "body": { "size": \(pngData.count), "data": "\(pngData.base64URLEncoded)" }
            },
            {
              "mimeType": "image/jpeg",
              "headers": [{ "name": "Content-ID", "value": "<hero@example>" }],
              "body": { "size": 2048, "attachmentId": "att-hero" }
            }
          ]
        }
        """
        let part = try JSONDecoder().decode(GmailResource.Part.self, from: Data(json.utf8))
        let rendered = try #require(MessageContent.designedHTML(of: part))
        #expect(rendered.contains("data:image/png;base64,\(pngData.base64EncodedString())"))
        #expect(rendered.contains("cid:hero@example"))

        let deferred = MessageContent.inlineImages(of: part, messageID: "m-1")
        #expect(deferred.count == 1)
        #expect(deferred.first?.contentID == "hero@example")
        #expect(deferred.first?.attachmentID == "att-hero")
        #expect(deferred.first?.mimeType == "image/jpeg")
    }

    @Test func brandingImagesWithoutDispositionOrMislabeledAreExcludedFromAttachments() throws {
        let pngData = Data([0x89, 0x50, 0x4E, 0x47])
        let html = #"""
        <img src="CID:nesto_en@example">
        <img src="cid:nesto_fr%40example">
        <img src="images/banner.png">
        """#
        let json = """
        {
          "mimeType": "multipart/mixed",
          "parts": [
            {
              "mimeType": "multipart/related",
              "parts": [
                {
                  "mimeType": "text/html",
                  "body": { "size": \(html.utf8.count), "data": "\(GmailFixture.base64URL(html))" }
                },
                {
                  "partId": "0.1",
                  "mimeType": "image/png",
                  "filename": "nesto_en.png",
                  "headers": [{ "name": "Content-ID", "value": "<nesto_en@example>" }],
                  "body": { "size": 1024, "attachmentId": "att-en" }
                },
                {
                  "partId": "0.2",
                  "mimeType": "application/octet-stream",
                  "filename": "nesto_fr.png",
                  "headers": [
                    { "name": "Content-Disposition", "value": "attachment; filename=\\"nesto_fr.png\\"" },
                    { "name": "Content-ID", "value": "<nesto_fr@example>" }
                  ],
                  "body": { "size": 1024, "attachmentId": "att-fr" }
                },
                {
                  "partId": "0.3",
                  "mimeType": "image/png",
                  "filename": "related_logo.png",
                  "body": { "size": 512, "attachmentId": "att-related" }
                },
                {
                  "partId": "0.4",
                  "mimeType": "image/png",
                  "filename": "banner.png",
                  "headers": [{ "name": "Content-Location", "value": "images/banner.png" }],
                  "body": { "size": 512, "attachmentId": "att-loc" }
                },
                {
                  "partId": "0.5",
                  "mimeType": "image/png",
                  "filename": "explicit_related.png",
                  "headers": [{ "name": "Content-Disposition", "value": "attachment; filename=\\"explicit_related.png\\"" }],
                  "body": { "size": 4096, "attachmentId": "att-rel-doc" }
                }
              ]
            },
            {
              "partId": "1",
              "mimeType": "image/png",
              "filename": "mixed_cid.png",
              "headers": [{ "name": "Content-ID", "value": "<mixed_cid@example>" }],
              "body": { "size": 512, "attachmentId": "att-mixed-cid" }
            },
            {
              "partId": "2",
              "mimeType": "application/pdf",
              "filename": "contract.pdf",
              "headers": [{ "name": "Content-Disposition", "value": "attachment; filename=\\"contract.pdf\\"" }],
              "body": { "size": 8192, "attachmentId": "att-pdf" }
            },
            {
              "partId": "3",
              "mimeType": "image/png",
              "filename": "real_photo.png",
              "headers": [{ "name": "Content-Disposition", "value": "attachment; filename=\\"real_photo.png\\"" }],
              "body": { "size": 16384, "attachmentId": "att-photo" }
            },
            {
              "partId": "4",
              "mimeType": "image/jpeg",
              "filename": "apple_mail_inline.jpg",
              "headers": [{ "name": "Content-Disposition", "value": "inline; filename=\\"apple_mail_inline.jpg\\"" }],
              "body": { "size": 32768, "attachmentId": "att-apple-inline" }
            },
            {
              "partId": "5",
              "mimeType": "image/png",
              "filename": "unreferenced_cid_attachment.png",
              "headers": [
                { "name": "Content-Disposition", "value": "attachment; filename=\\"unreferenced_cid_attachment.png\\"" },
                { "name": "Content-ID", "value": "<unused@example>" }
              ],
              "body": { "size": 2048, "attachmentId": "att-unused-cid" }
            }
          ]
        }
        """
        let part = try JSONDecoder().decode(GmailResource.Part.self, from: Data(json.utf8))

        let attachments = MessageContent.attachments(of: part, messageID: "m-2")
        #expect(attachments.map(\.filename) == [
            "explicit_related.png",
            "contract.pdf",
            "real_photo.png",
            "apple_mail_inline.jpg",
            "unreferenced_cid_attachment.png"
        ])

        let inlineImages = MessageContent.inlineImages(of: part, messageID: "m-2")
        #expect(inlineImages.map(\.contentID) == ["nesto_en@example", "nesto_fr@example", "mixed_cid@example", "unused@example"])
        #expect(inlineImages.first(where: { $0.contentID == "nesto_fr@example" })?.mimeType == "image/png")

        let dataURI = "data:image/png;base64,\(pngData.base64EncodedString())"
        let replacedEN = MessageContent.replacingCID("nesto_en@example", with: dataURI, in: html)
        #expect(replacedEN.contains(dataURI))
        #expect(!replacedEN.localizedCaseInsensitiveContains("cid:nesto_en@example"))
        let replacedFR = MessageContent.replacingCID("nesto_fr@example", with: dataURI, in: html)
        #expect(replacedFR.contains(dataURI))
        #expect(!replacedFR.localizedCaseInsensitiveContains("cid:nesto_fr%40example"))
    }

    @Test func perMessageReplyReplyAllAndForwardTargetChosenMessage() throws {
        let store = Fixture.store()
        let thread = try #require(store.thread("lease-renewal"))
        let firstMessage = try #require(thread.messages.first)

        let reply = Draft.reply(to: firstMessage, in: thread, from: store.account, all: false)
        #expect(reply.threadID == thread.id)
        #expect(reply.to == [firstMessage.sender])
        #expect(reply.cc.isEmpty)
        #expect(reply.quoted == firstMessage.body)

        let replyAll = Draft.reply(to: firstMessage, in: thread, from: store.account, all: true)
        #expect(replyAll.to.contains(firstMessage.sender))
        #expect(!replyAll.cc.contains(store.account))

        let forward = Draft.forward(firstMessage, in: thread)
        #expect(forward.threadID == nil)
        #expect(forward.isForward)
        #expect(forward.subject.hasPrefix("Fwd:"))
        #expect(forward.quoted?.contains(firstMessage.body) == true)
    }

    @Test func multiSelectAndBulkTriageArchiveTrashReadAndStar() {
        let store = Fixture.store()
        store.toggleSelection("dental")
        store.toggleSelection("hike")
        #expect(store.selectedThreadIDs == ["dental", "hike"])

        store.setStarred(Array(store.selectedThreadIDs), isStarred: true)
        #expect(store.thread("dental")?.isStarred == true)
        #expect(store.thread("hike")?.isStarred == true)
        #expect(store.selectedThreadIDs.isEmpty)

        store.markUnread(["dental", "hike"], isUnread: false)
        #expect(store.thread("dental")?.isUnread == false)
        #expect(store.thread("hike")?.isUnread == false)

        store.trash(["dental", "hike"])
        #expect(store.thread("dental")?.folder == .trash)
        #expect(store.thread("hike")?.folder == .trash)
        #expect(store.toast?.title == "Deleted 2")

        store.undo()
        #expect(store.thread("dental")?.folder == .inbox)
        #expect(store.thread("hike")?.folder == .inbox)
    }

    @Test func selectRangeCoversVisualOrder() {
        let store = Fixture.store()
        store.select("lease-renewal")
        store.selectRange(to: "library")
        #expect(store.selectedThreadIDs.contains("lease-renewal"))
        #expect(store.selectedThreadIDs.contains("dental"))
        #expect(store.selectedThreadIDs.contains("library"))
    }

    @Test func undoSendCancelsDeliveryAndRestoresDraft() async {
        let store = Fixture.store()
        let before = store.threads.count
        let draft = Draft(to: [SampleData.dan], subject: "Hold on", body: "Wait a second")
        store.scheduleSend(draft, delay: .seconds(5))
        #expect(store.toast?.title == "Sending…")
        #expect(store.threads.count == before)

        store.undo()
        #expect(store.toast == nil)
        #expect(store.cancelledDraft == draft)
        #expect(store.threads.count == before)
    }

    @Test func searchFilterChipsAndRecentSearches() {
        let store = Fixture.store()

        store.recordSearch("lease")
        store.recordSearch("dental")
        store.recordSearch("LEASE")
        #expect(store.recentSearches == ["LEASE", "dental"])

        store.searchQuery = "lease"
        store.search()
        let allMatches = store.searchResults.count
        store.setSearchFilter(.attachments)
        #expect(store.searchResults.count <= allMatches)
        #expect(store.searchResults.allSatisfy { $0.thread.hasAttachments })

        store.clearRecentSearches()
        #expect(store.recentSearches.isEmpty)
    }

    @Test func labelCreateRenameAndDelete() async throws {
        let store = Fixture.store()
        await store.createLabel(named: "Receipts")
        let created = try #require(store.labels.first { $0.name == "Receipts" })

        store.setLabel(created.id, on: "dental", isOn: true)
        #expect(store.thread("dental")?.labelIDs.contains(created.id) == true)

        await store.renameLabel(created.id, to: "Taxes")
        #expect(store.label(created.id)?.name == "Taxes")

        store.show(.label(created.id))
        await store.deleteLabel(created.id)
        #expect(store.label(created.id) == nil)
        #expect(store.thread("dental")?.labelIDs.contains(created.id) == false)
        #expect(store.selection == .mailbox(.inbox))
    }

    @Test func customSnoozeDateHidesAndUndoesThread() {
        let store = Fixture.store()
        let targetDate = Fixture.now.addingTimeInterval(3 * 3600)
        store.snooze("hike", until: targetDate)
        #expect(store.thread("hike")?.snoozedUntil == targetDate)
        #expect(!store.visibleThreads.map(\.id).contains("hike"))

        store.undo()
        #expect(store.thread("hike")?.snoozedUntil == nil)
        #expect(store.visibleThreads.map(\.id).contains("hike"))
    }

    @Test func darkModeHTMLInjectsAdaptiveStyles() {
        let light = HTMLDocument.page(for: "<p>Newsletter</p>", darkAdapted: false)
        let dark = HTMLDocument.page(for: "<p>Newsletter</p>", darkAdapted: true)
        #expect(light.contains("light only"))
        #expect(light.contains("background: #fff"))
        #expect(dark.contains("light only"))
        #expect(dark.contains("background: #141a19"))
        #expect(!dark.contains("filter"))
        #expect(dark.contains("<html data-quill-adapt>"))
        #expect(!light.contains("<html data-quill-adapt>"))

        let ownDark = "<style>@media (prefers-color-scheme: dark) { p { color: #eee } }</style><p>Hi</p>"
        #expect(HTMLDocument.page(for: ownDark, darkAdapted: true).contains("\"light dark\""))
        #expect(HTMLDocument.page(for: ownDark, darkAdapted: false).contains("\"light only\""))
        #expect(!HTMLDocument.page(for: ownDark, darkAdapted: true).contains("<html data-quill-adapt>"))
        let nestedScheme = #"<meta name="color-scheme" content="light dark"><p>Hi</p>"#
        #expect(!HTMLDocument.page(for: nestedScheme).contains(#"content="light dark""#))
    }

    @Test func printableHTMLIncludesSubjectAndMessages() throws {
        let store = Fixture.store()
        let thread = try #require(store.thread("lease-renewal"))
        let html = ThreadPrinter.shared.printableHTML(for: thread, timestamp: store.timestamp)
        #expect(html.contains(thread.subject))
        for message in thread.messages {
            #expect(html.contains(message.sender.displayName))
        }
    }

    @Test func preferencesAndAccountRegistryPersist() {
        let suiteName = "quill.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = MailPreferences(defaults: defaults)
        #expect(prefs.undoSendEnabled == true)
        #expect(prefs.darkModeHTML == false)
        #expect(prefs.activeSignature == nil)

        prefs.undoSendEnabled = false
        prefs.darkModeHTML = true
        prefs.signatureEnabled = true
        prefs.signature = "Best,\nMax"
        prefs.leadingSwipe = .star
        prefs.trailingSwipe = .delete

        let reloaded = MailPreferences(defaults: defaults)
        #expect(reloaded.undoSendEnabled == false)
        #expect(reloaded.darkModeHTML == true)
        #expect(reloaded.activeSignature == "Best,\nMax")
        #expect(reloaded.leadingSwipe == .star)
        #expect(reloaded.trailingSwipe == .delete)

        let registry = AccountRegistry(defaults: defaults)
        let first = AccountRecord(
            id: "max@example.com",
            name: "Max",
            email: "max@example.com",
            photoURL: nil,
            keychainAccount: "default",
            archiveFilename: "mailbox.json"
        )
        let second = AccountRecord(
            id: "work@example.com",
            name: "Work",
            email: "work@example.com",
            photoURL: nil,
            keychainAccount: AccountRegistry.keychainAccount(for: "work@example.com"),
            archiveFilename: AccountRegistry.archiveFilename(for: "work@example.com")
        )
        registry.upsert(first)
        registry.upsert(second)
        registry.activeID = second.id
        #expect(registry.accounts.count == 2)
        #expect(registry.activeID == "work@example.com")

        registry.remove(id: second.id)
        #expect(registry.accounts.map(\.id) == ["max@example.com"])
        #expect(registry.activeID == "max@example.com")
    }
}
