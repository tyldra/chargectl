import Foundation
import Testing

@Suite struct AppReleaseTests {
    func latest(_ url: String) -> AppRelease? {
        URL(string: url).flatMap { AppRelease.parse(latest: $0) }
    }

    @Test func readsTheTagTheLatestRedirectEndsAt() throws {
        let release = try #require(latest("https://github.com/tyldra/chargectl/releases/tag/v0.2.0"))
        #expect(release.version == "0.2.0")
        #expect(
            release.archive.absoluteString
                == "https://github.com/tyldra/chargectl/releases/download/v0.2.0/Chargectl-0.2.0.zip")
    }

    @Test func downloadsOnlyFromThisRepository() {
        #expect(latest("https://github.com/someone/chargectl/releases/tag/v0.2.0") == nil)
        #expect(latest("https://example.com/tyldra/chargectl/releases/tag/v0.2.0") == nil)
        #expect(latest("http://github.com/tyldra/chargectl/releases/tag/v0.2.0") == nil)
        #expect(latest("https://github.com:8443/tyldra/chargectl/releases/tag/v0.2.0") == nil)
        #expect(latest("https://github.com/tyldra/chargectl/releases/tag/v0.2.0?x=1") == nil)
    }

    @Test func skipsPagesThatAreNotARelease() {
        // GitHub shows the list of releases when there is no latest one.
        #expect(latest("https://github.com/tyldra/chargectl/releases") == nil)
        #expect(latest("https://github.com/tyldra/chargectl/releases/latest") == nil)
        #expect(latest("https://github.com/tyldra/chargectl/releases/tag/nightly") == nil)
        #expect(latest("https://github.com/tyldra/chargectl/releases/tag/v0.2") == nil)
        #expect(latest("https://github.com/tyldra/chargectl/releases/tag/v0.2.0/extra") == nil)
    }

    @Test func installsOnlyTheReleaseTheSignedFileLists() throws {
        let release = try #require(latest("https://github.com/tyldra/chargectl/releases/tag/v0.2.0"))
        func checksum(_ signed: RemoteConfig.SignedRelease?) -> String? {
            release.signedChecksum(in: RemoteConfig(items: [], release: signed))
        }
        #expect(checksum(nil) == nil)
        #expect(checksum(.init(version: "0.1.0", sha256: ["Chargectl-0.2.0.zip": "ab"])) == nil)
        // Keynook's feed is signed with the same key.
        #expect(checksum(.init(version: "0.2.0", sha256: ["keynook-0.2.0-macos.tar.gz": "ab"])) == nil)
        #expect(checksum(.init(version: "0.2.0", sha256: ["Chargectl-0.2.0.zip": "ab"])) == "ab")
    }

    @Test func offersASkippedVersionOnlyWhenAsked() throws {
        let release = try #require(latest("https://github.com/tyldra/chargectl/releases/tag/v0.2.0"))
        let signed = RemoteConfig(items: [], release: .init(version: "0.2.0", sha256: ["Chargectl-0.2.0.zip": "ab"]))
        func offer(installed: String = "0.1.0", config: RemoteConfig = signed, skipped: String?, manual: Bool = false)
            -> AppRelease.Offer
        {
            release.offer(installed: installed, config: config, skipped: skipped, manual: manual)
        }
        #expect(offer(skipped: nil) == .available)
        #expect(offer(skipped: "0.2.0") == .skipped)
        #expect(offer(skipped: "0.2.0", manual: true) == .available)
        // Skipping one version does not skip the next.
        #expect(offer(skipped: "0.1.5") == .available)
        #expect(offer(installed: "0.2.0", skipped: nil, manual: true) == .upToDate)
        #expect(offer(config: RemoteConfig(items: [], release: nil), skipped: nil, manual: true) == .upToDate)
    }

    @Test func linksEachVersionsReleaseNotes() {
        #expect(
            AppRelease.notes("0.3.12")?.absoluteString == "https://github.com/tyldra/chargectl/releases/tag/v0.3.12")
        #expect(AppRelease.notes("unknown") == nil)
    }

    @Test func comparesVersionsNumerically() {
        #expect(AppRelease.isNewer("0.1.10", than: "0.1.9"))
        #expect(AppRelease.isNewer("1.0.0", than: "0.9.9"))
        #expect(AppRelease.isNewer("0.1.7", than: "0.1.7") == false)
        #expect(AppRelease.isNewer("0.1.6", than: "0.1.7") == false)
        #expect(AppRelease.isNewer("0.2", than: "0.1.7") == false)
        #expect(AppRelease.isNewer("0.2.0", than: "unknown") == false)
    }
}
