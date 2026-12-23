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
}
