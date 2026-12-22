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

/// Follows which app is in front and says when to switch profile.
/// A profile picked by hand stays until a different app comes to the front: Kursor's own windows
/// don't count as an app, so opening the dashboard and going back keeps the choice.
public struct AutoSwitcher: Sendable {
    private let ownBundleID: String?
    /// The last app in front other than Kursor.
    private var frontApp: String?

    public init(ownBundleID: String?) { self.ownBundleID = ownBundleID }

    /// Call whenever an app comes to the front, also while auto-switch is off.
    public mutating func appActivated(_ bundleID: String?, enabled: Bool, in profiles: [Profile],
                                      activeID: UUID?) -> Profile? {
        if bundleID != nil, bundleID == ownBundleID { return nil }
        let returned = bundleID != nil && bundleID == frontApp
        frontApp = bundleID
        guard enabled, !returned else { return nil }
        return AutoSwitch.profile(forApp: bundleID, in: profiles, activeID: activeID)
    }

    /// The profile for the app in front, for when auto-switch has just been turned on.
    /// `frontmost` is used when no app has come to the front since Kursor started.
    public func turnedOn(frontmost: String?, in profiles: [Profile], activeID: UUID?) -> Profile? {
        AutoSwitch.profile(forApp: frontApp ?? frontmost, in: profiles, activeID: activeID)
    }
}
