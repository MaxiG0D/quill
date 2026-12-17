import Foundation

struct URLSessionHTTPClient: HTTPClient {
    var session = URLSession.shared

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        // A connection that went stale while the app slept ("network connection was lost") says
        // nothing about the network now. Reads are safe to repeat, so they get a fresh connection.
        let isRepeatable = ["GET", "HEAD"].contains((request.httpMethod ?? "GET").uppercased())
        var attempt = 0
        while true {
            do {
                let (data, response) = try await session.data(for: request)
                guard let response = response as? HTTPURLResponse else {
                    throw URLError(.badServerResponse)
                }
                return (data, response)
            } catch let error as URLError where isRepeatable && attempt < 2 && error.isStaleConnection {
                attempt += 1
                try await Task.sleep(for: .milliseconds(300 * attempt))
            }
        }
    }
}

extension URLError {
    /// Failures that come from a dropped or stale connection and usually vanish on a retry.
    var isStaleConnection: Bool {
        [.networkConnectionLost, .timedOut, .cannotConnectToHost, .secureConnectionFailed,
         .dnsLookupFailed, .cannotFindHost].contains(code)
    }
}
