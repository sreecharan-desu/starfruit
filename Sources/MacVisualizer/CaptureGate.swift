/// Tracks which capture attempt is current, so one that finishes starting after
/// `stop()` (or after a newer `start()`) can be recognised and torn down.
struct CaptureGate {
    private(set) var isActive = false
    private var session = 0

    /// Returns a token for the new attempt, or nil if one is already active.
    mutating func start() -> Int? {
        guard !isActive else { return nil }
        isActive = true
        session += 1
        return session
    }

    mutating func stop() {
        isActive = false
    }

    func isCurrent(_ token: Int) -> Bool {
        isActive && token == session
    }
}
