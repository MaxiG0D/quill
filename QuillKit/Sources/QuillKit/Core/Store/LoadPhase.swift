enum LoadPhase: Equatable, Sendable {
    case idle, loading, loaded
    case failed(String)

    var isFailed: Bool {
        if case .failed = self { true } else { false }
    }
}
