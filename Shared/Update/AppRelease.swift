import Foundation

/// The latest published Chargectl release, found where GitHub's releases/latest page redirects.
nonisolated struct AppRelease: Equatable, Sendable {
    var version: String
    /// The release's Chargectl.zip.
    var archive: URL

    /// The changelog at the release's tag.
    var changelog: URL {
        URL(string: "https://raw.githubusercontent.com/tyldra/chargectl/v\(version)/CHANGELOG.md")!
    }

    /// Redirects to the newest release that is not a draft or prerelease. GitHub's API would allow
    /// only 60 requests an hour per address, shared by every Mac behind the same router.
    static let latest = URL(string: "https://github.com/tyldra/chargectl/releases/latest")!

    /// What a check makes of a release.
    enum Offer: Equatable, Sendable {
        /// Not newer than the installed version, or not signed for updates yet.
        case upToDate
        /// Put away with Skip This Version; only a check the person asked for offers it.
        case skipped
        case available
    }

    /// The release a releases/latest redirect ended at,
    /// https://github.com/tyldra/chargectl/releases/tag/vMAJOR.MINOR.PATCH. nil for any other page,
    /// such as the list of releases GitHub shows when there is none. The zip's SHA-256 comes from
    /// the signed remote config, not from GitHub.
    static func parse(latest url: URL) -> AppRelease? {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false), parts.scheme == "https",
            parts.host == "github.com", parts.port == nil, parts.user == nil, parts.query == nil,
            parts.fragment == nil, parts.path.hasPrefix(tagPath)
        else { return nil }
        let version = String(parts.path.dropFirst(tagPath.count))
        guard components(version) != nil,
            let archive = URL(string: "\(repository)/releases/download/v\(version)/\(archiveName)")
        else { return nil }
        return AppRelease(version: version, archive: archive)
    }

    /// The page with a version's release notes; nil when it is not MAJOR.MINOR.PATCH.
    static func notes(_ version: String) -> URL? {
        guard components(version) != nil else { return nil }
        return URL(string: "\(repository)/releases/tag/v\(version)")
    }

    /// The SHA-256 the remote config gives this release's zip; nil until its maintainers have
    /// signed this release.
    func signedChecksum(in config: RemoteConfig) -> String? {
        guard let signed = config.release, signed.version == version else { return nil }
        return signed.sha256[Self.archiveName]
    }

    /// Whether a check offers this release: it must be newer than the installed version and signed
    /// for updates. A version put away with Skip This Version comes back only when the person
    /// checks for updates themselves.
    func offer(installed: String, config: RemoteConfig, skipped: String?, manual: Bool) -> Offer {
        guard Self.isNewer(version, than: installed), signedChecksum(in: config) != nil else { return .upToDate }
        return version == skipped && !manual ? .skipped : .available
    }

    /// Compares MAJOR.MINOR.PATCH numerically; false when either is not in that form.
    static func isNewer(_ version: String, than installed: String) -> Bool {
        guard let new = components(version), let old = components(installed) else { return false }
        return new.lexicographicallyPrecedes(old) == false && new != old
    }

    static func components(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == 3, parts.allSatisfy({ ($0 ?? -1) >= 0 }) else { return nil }
        return parts.compactMap { $0 }
    }

    private static let archiveName = "Chargectl.zip"
    private static let repository = "https://github.com/tyldra/chargectl"
    private static let tagPath = "/tyldra/chargectl/releases/tag/v"
}
