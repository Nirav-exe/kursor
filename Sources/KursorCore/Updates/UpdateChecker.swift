import Foundation

public enum UpdateStatus: Equatable, Sendable {
    case upToDate
    case updateAvailable(version: String, url: URL)
    case failed(String)
}

/// Asks GitHub for Kursor's latest release and compares it to the installed version.
/// This is Kursor's only network request. It sends no data beyond the app version in the
/// User-Agent, and it never downloads or installs anything.
public struct UpdateChecker: Sendable {
    static let latestRelease = URL(string: "https://api.github.com/repos/Nirav-exe/kursor/releases/latest")!
    static let releasesPage = URL(string: "https://github.com/Nirav-exe/kursor/releases")!

    private let installed: String

    public init(installed: String) {
        self.installed = installed
    }

    public func check() async -> UpdateStatus {
        // Ephemeral, with cookies and cache off: nothing is kept between checks.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        do {
            let (data, response) = try await session.data(for: Self.request(installed: installed))
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch code {
            case 200: return Self.status(from: data, installed: installed)
            case 403, 429: return .failed("GitHub is limiting requests, try again later")
            default: return .failed("GitHub answered with error \(code)")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    static func request(installed: String) -> URLRequest {
        var request = URLRequest(url: latestRelease, timeoutInterval: 10)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Kursor/\(installed)", forHTTPHeaderField: "User-Agent")
        return request
    }

    static func status(from data: Data, installed: String) -> UpdateStatus {
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              components(release.tagName) != nil else {
            return .failed("GitHub's answer could not be read")
        }
        guard isVersion(release.tagName, newerThan: installed) else { return .upToDate }
        return .updateAvailable(version: withoutPrefix(release.tagName), url: trustedPage(release.htmlURL))
    }

    /// Compares number by number, so 1.0.10 is newer than 1.0.9. Prereleases never count as newer.
    static func isVersion(_ candidate: String, newerThan installed: String) -> Bool {
        guard !candidate.contains("-"), let new = components(candidate), let old = components(installed) else {
            return false
        }
        for i in 0..<max(new.count, old.count) {
            let a = i < new.count ? new[i] : 0, b = i < old.count ? old[i] : 0
            if a != b { return a > b }
        }
        return false
    }

    /// The numbers in "v1.2.3" or "1.2.3-beta.1", or nil if it is not a version.
    private static func components(_ version: String) -> [Int]? {
        let core = withoutPrefix(version).prefix { $0 != "-" && $0 != "+" }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        return parts.contains(nil) ? nil : parts.compactMap { $0 }
    }

    private static func withoutPrefix(_ version: String) -> String {
        version.hasPrefix("v") ? String(version.dropFirst()) : version
    }

    /// Only ever opens Kursor's own releases on GitHub, whatever the answer says.
    private static func trustedPage(_ link: String) -> URL {
        guard link.hasPrefix(releasesPage.absoluteString + "/"), !link.contains(".."), !link.contains("%"),
              let url = URL(string: link) else { return releasesPage }
        return url
    }

    private struct Release: Decodable {
        let tagName: String
        let htmlURL: String

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
        }
    }
}
