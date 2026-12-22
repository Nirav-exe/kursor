import Foundation

/// Which Kursor this is: the everyday app, or Kursor Dev, the development build that
/// scripts/bundle.sh makes by default with a bundle ID ending in ".dev".
public enum AppVariant {
    public static let isDevelopment = isDevelopment(bundleIdentifier: Bundle.main.bundleIdentifier)
    /// The app's name, also used for its Application Support folder.
    public static let name = name(bundleIdentifier: Bundle.main.bundleIdentifier)

    static func isDevelopment(bundleIdentifier: String?) -> Bool { bundleIdentifier?.hasSuffix(".dev") == true }
    static func name(bundleIdentifier: String?) -> String {
        isDevelopment(bundleIdentifier: bundleIdentifier) ? "Kursor Dev" : "Kursor"
    }
}
