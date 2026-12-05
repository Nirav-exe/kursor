import Foundation

/// Picks the profile to switch to when another app comes to the front.
public enum AutoSwitch {
    /// The first profile that lists `bundleID` (case-insensitive), or nil.
    /// Returns nil when that profile is already active, so nothing is re-applied.
    public static func profile(forApp bundleID: String?, in profiles: [Profile], activeID: UUID?) -> Profile? {
        guard let bundleID, !bundleID.isEmpty else { return nil }
        let match = profiles.first { profile in
            profile.autoActivateBundleIDs.contains { $0.caseInsensitiveCompare(bundleID) == .orderedSame }
        }
        guard let match, match.id != activeID else { return nil }
        return match
    }
}
