import Foundation
import Testing

@Suite struct AppReleaseTests {
    func payload(tag: String = "v0.2.0", draft: Bool = false, prerelease: Bool = false, assets: [String]? = nil)
        -> Data
    {
        let names = assets ?? ["Chargectl-0.2.0.zip", "chargectl.rb"]
        let list = names.map {
            #"{"name":"\#($0)","browser_download_url":"https://github.com/tyldra/chargectl/releases/download/\#(tag)/\#($0)"}"#
        }
        return Data(
            #"{"tag_name":"\#(tag)","draft":\#(draft),"prerelease":\#(prerelease),"assets":[\#(list.joined(separator: ","))]}"#
                .utf8)
    }

    @Test func parsesTheZip() throws {
        let release = try #require(AppRelease.parse(payload()))
        #expect(release.version == "0.2.0")
        #expect(release.archive.lastPathComponent == "Chargectl-0.2.0.zip")
    }

    @Test func installsOnlyTheReleaseTheSignedFileLists() throws {
        let release = try #require(AppRelease.parse(payload()))
        func checksum(_ signed: RemoteConfig.SignedRelease?) -> String? {
            release.signedChecksum(in: RemoteConfig(items: [], release: signed))
        }
        #expect(checksum(nil) == nil)
        #expect(checksum(.init(version: "0.1.0", sha256: ["Chargectl-0.2.0.zip": "ab"])) == nil)
        // Keynook's feed is signed with the same key.
        #expect(checksum(.init(version: "0.2.0", sha256: ["keynook-0.2.0-macos.tar.gz": "ab"])) == nil)
        #expect(checksum(.init(version: "0.2.0", sha256: ["Chargectl-0.2.0.zip": "ab"])) == "ab")
    }

    @Test func downloadsOnlyFromThisRepository() {
        let data = String(decoding: payload(), as: UTF8.self)
            .replacingOccurrences(of: "github.com/tyldra/", with: "github.com/someone/")
        #expect(AppRelease.parse(Data(data.utf8)) == nil)
    }

    @Test func skipsDraftsPrereleasesAndIncompleteReleases() {
        #expect(AppRelease.parse(payload(draft: true)) == nil)
        #expect(AppRelease.parse(payload(prerelease: true)) == nil)
        #expect(AppRelease.parse(payload(assets: ["chargectl.rb"])) == nil)
        #expect(AppRelease.parse(payload(tag: "nightly")) == nil)
        #expect(AppRelease.parse(Data("not json".utf8)) == nil)
    }

    @Test func comparesVersionsNumerically() {
        #expect(AppRelease.isNewer("0.1.10", than: "0.1.9"))
        #expect(AppRelease.isNewer("1.0.0", than: "0.9.9"))
        #expect(!AppRelease.isNewer("0.1.7", than: "0.1.7"))
        #expect(!AppRelease.isNewer("0.1.6", than: "0.1.7"))
        #expect(!AppRelease.isNewer("0.2", than: "0.1.7"))
        #expect(!AppRelease.isNewer("0.2.0", than: "unknown"))
    }
}
