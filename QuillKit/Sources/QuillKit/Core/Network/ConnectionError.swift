import Foundation
import Network

extension Error {
    /// The work was cancelled (a screen went away, a newer request replaced it). Never a failure
    /// to tell anyone about; whoever cancelled it decides whether it needs doing again.
    var isCancellation: Bool {
        if self is CancellationError { return true }
        let error = self as NSError
        return error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled
    }

    /// The device could not reach the network for now: no signal, a tunnel, a switch between
    /// Wi-Fi and cellular, a dropped or stale connection. Never worth alarming anyone over.
    var isConnectionProblem: Bool {
        if let error = self as? URLError {
            return error.isConnectionProblem
        }
        if (self as NSError).domain == NSURLErrorDomain {
            return URLError(URLError.Code(rawValue: (self as NSError).code)).isConnectionProblem
        }
        return false
    }
}

extension URLError {
    var isConnectionProblem: Bool {
        switch code {
        case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost,
             .cannotFindHost, .dnsLookupFailed, .secureConnectionFailed, .dataNotAllowed,
             .internationalRoamingOff, .callIsActive, .resourceUnavailable:
            true
        default:
            false
        }
    }
}

/// Reports each time the device regains a network, including a switch from one to another.
enum NetworkWatcher {
    static func reconnections() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            let state = State()
            monitor.pathUpdateHandler = { path in
                let key = path.availableInterfaces.map(\.name).joined(separator: ",")
                let isUp = path.status == .satisfied
                if state.update(isUp: isUp, key: key) {
                    continuation.yield()
                }
            }
            monitor.start(queue: DispatchQueue(label: "quill.network"))
            continuation.onTermination = { _ in monitor.cancel() }
        }
    }

    private final class State: @unchecked Sendable {
        private let lock = NSLock()
        private var wasUp: Bool?
        private var key = ""

        /// True when the network came back, or moved to other interfaces while up.
        func update(isUp: Bool, key newKey: String) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            defer { wasUp = isUp; key = newKey }
            guard let wasUp else { return false }
            return isUp && (!wasUp || newKey != key)
        }
    }
}
