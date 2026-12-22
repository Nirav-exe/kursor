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
/// - An app listed in a profile switches to that profile.
/// - Leaving for an app no profile lists goes back to the profile active before that switch.
/// - A profile picked by hand stays until a different app comes to the front.
/// Kursor's own windows and system windows (the lock screen, password prompts) don't count as apps,
/// so opening the dashboard and going back changes nothing.
public struct AutoSwitcher: Sendable {
    private let ownBundleID: String?
    /// The last app in front, not counting Kursor.
    private var frontApp: String?
    /// The last automatic switch, until it is undone or a profile is picked by hand.
    private var lastSwitch: (from: UUID?, to: UUID)?

    public init(ownBundleID: String?) { self.ownBundleID = ownBundleID }

    /// Call whenever an app comes to the front, also while auto-switch is off.
    /// `isRegularApp` is false for apps without a Dock icon, which count only if a profile lists them.
    public mutating func appActivated(_ bundleID: String?, isRegularApp: Bool = true, enabled: Bool,
                                      in profiles: [Profile], activeID: UUID?) -> Profile? {
        if bundleID != nil, bundleID == ownBundleID { return nil }
        let listed = AutoSwitch.profile(forApp: bundleID, in: profiles, activeID: nil)
        guard isRegularApp || listed != nil else { return nil }
        let returned = bundleID != nil && bundleID == frontApp
        frontApp = bundleID
        guard enabled else { lastSwitch = nil; return nil }
        guard !returned else { return nil }
        if let listed { return switching(to: listed, activeID: activeID) }

        defer { lastSwitch = nil }
        guard let lastSwitch, lastSwitch.to == activeID else { return nil }
        return profiles.first { $0.id == lastSwitch.from }
    }

    /// The profile for the app in front, for when auto-switch has just been turned on.
    /// `frontmost` is used when no app has come to the front since Kursor started.
    public mutating func turnedOn(frontmost: String?, in profiles: [Profile], activeID: UUID?) -> Profile? {
        guard let listed = AutoSwitch.profile(forApp: frontApp ?? frontmost, in: profiles, activeID: nil) else { return nil }
        return switching(to: listed, activeID: activeID)
    }

    /// Call when a profile is picked by hand, so leaving the app doesn't undo it.
    public mutating func pickedByHand() { lastSwitch = nil }

    private mutating func switching(to profile: Profile, activeID: UUID?) -> Profile? {
        guard profile.id != activeID else { return nil }
        lastSwitch = (activeID, profile.id)
        return profile
    }
}
