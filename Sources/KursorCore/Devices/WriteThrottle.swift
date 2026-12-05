import Foundation

/// Spaces out writes to a device. The EvoFox keyboard saves its lighting to its own
/// memory on every write, so live edits (dragging a colour or brightness) must not
/// reach it more than about once a second.
public struct WriteThrottle: Sendable {
    public let minimumInterval: TimeInterval
    private var lastWrite: Date?

    public init(minimumInterval: TimeInterval) {
        self.minimumInterval = minimumInterval
    }

    /// How long to wait, from `now`, before the next write may go out. Reserves that slot,
    /// so a caller that waits the returned time can write without asking again.
    public mutating func reserve(now: Date) -> TimeInterval {
        let earliest = lastWrite.map { $0.addingTimeInterval(minimumInterval) } ?? now
        let slot = max(now, earliest)
        lastWrite = slot
        return slot.timeIntervalSince(now)
    }
}
