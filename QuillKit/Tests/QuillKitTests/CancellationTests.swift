import Foundation
import Testing
@testable import QuillKit

@MainActor
struct CancellationTests {
    @Test func cancelledWorkIsNeverReported() {
        let store = Fixture.store()
        store.report(CancellationError())
        store.report(URLError(.cancelled))
        store.report(NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled))
        #expect(store.alert == nil)
    }

    @Test func realFailuresStillShow() {
        let store = Fixture.store()
        store.report(URLError(.badServerResponse))
        #expect(store.alert != nil)
    }

    @Test func cancellationIsNotAConnectionProblem() {
        #expect(URLError(.cancelled).isCancellation)
        #expect(!URLError(.cancelled).isConnectionProblem)
        #expect(!URLError(.timedOut).isCancellation)
    }

    @Test func cancelledEditsAreSentAgainInOrder() async throws {
        let service = CancellingService(cancellations: 2)
        let store = MailStore(service: service, clock: { Fixture.now }, defaults: nil)
        await store.load()
        store.archive("dental")
        store.setStarred(["dental"], isStarred: true)
        for _ in 0..<200 where await service.applied.count < 2 {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(await service.applied == [.move(.archive), .setStarred(true)])
        #expect(store.thread("dental")?.folder == .archive)
        #expect(store.alert == nil)
    }

    @Test func editsThatKeepBeingCancelledStopTrying() async throws {
        let service = CancellingService(cancellations: .max)
        let store = MailStore(service: service, clock: { Fixture.now }, defaults: nil)
        await store.load()
        store.archive("dental")
        for _ in 0..<200 where store.thread("dental")?.folder != .inbox {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(store.thread("dental")?.folder == .inbox)
        #expect(await service.attempts == 4)
        #expect(store.alert == nil)
    }
}

/// Cancels the first few changes it is given, then takes them.
private actor CancellingService: MailService {
    private let cancellations: Int
    private(set) var attempts = 0
    private(set) var applied: [ThreadChange] = []

    init(cancellations: Int) {
        self.cancellations = cancellations
    }

    func apply(_ change: ThreadChange, to ids: [MailThread.ID]) async throws {
        attempts += 1
        if attempts <= cancellations { throw CancellationError() }
        applied.append(change)
    }

    func snapshot() async throws -> MailSnapshot { Fixture.snapshot }
    func send(_ draft: Draft) async throws {}
    func search(_ query: String) async throws -> [MailThread] { [] }
}
