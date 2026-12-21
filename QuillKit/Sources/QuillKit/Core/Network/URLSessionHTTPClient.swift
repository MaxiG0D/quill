import Foundation

struct URLSessionHTTPClient: HTTPClient {
    /// Waits for a connection instead of failing at once, so a tunnel or a switch between
    /// networks passes without an error.
    var session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.waitsForConnectivity = true
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 120
        return URLSession(configuration: configuration)
    }()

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
            } catch let error as URLError where isRepeatable && attempt < 3 && error.isConnectionProblem {
                attempt += 1
                try await Task.sleep(for: .milliseconds(300 * attempt))
            }
        }
    }
}
