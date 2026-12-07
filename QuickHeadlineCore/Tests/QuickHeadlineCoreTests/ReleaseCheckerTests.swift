import XCTest
@testable import QuickHeadlineCore

final class ReleaseCheckerTests: XCTestCase {
    func testNewerVersionDetection() {
        XCTAssertTrue(ReleaseChecker.isNewer(tag: "v0.2.0", than: "0.1.0"))
        XCTAssertTrue(ReleaseChecker.isNewer(tag: "0.1.1", than: "0.1.0"))
        XCTAssertTrue(ReleaseChecker.isNewer(tag: "v1.0", than: "0.9.9"))
        // 숫자 단위 비교: 문자열 비교라면 0.10.0 < 0.9.0이 된다.
        XCTAssertTrue(ReleaseChecker.isNewer(tag: "v0.10.0", than: "0.9.0"))
        XCTAssertFalse(ReleaseChecker.isNewer(tag: "v0.1.0", than: "0.1.0"))
        XCTAssertFalse(ReleaseChecker.isNewer(tag: "v0.1", than: "0.1.0"))
    }

    func testPrereleaseSuffixDoesNotBeatSameCoreVersion() {
        XCTAssertFalse(ReleaseChecker.isNewer(tag: "v0.2.0-rc1", than: "0.2.0"))
        XCTAssertTrue(ReleaseChecker.isNewer(tag: "v0.2.1-rc1", than: "0.2.0"))
    }

    func testNormalizedVersionRemovesOnlyLeadingV() {
        XCTAssertEqual(ReleaseChecker.normalizedVersion("v0.2.0"), "0.2.0")
        XCTAssertEqual(ReleaseChecker.normalizedVersion("V1.2.3"), "1.2.3")
        XCTAssertEqual(ReleaseChecker.normalizedVersion(" 0.3.0 "), "0.3.0")
    }

    func testAvailableUpdateVersionDropsPrefix() {
        let update = AvailableUpdate(tag: "v0.2.0", htmlURL: "https://example.com", notes: "")
        XCTAssertEqual(update.version, "0.2.0")
    }

    func testDecodesReleaseNotesBody() throws {
        let json = """
        {
          "tag_name": "v0.2.0",
          "html_url": "https://github.com/BoraSarang/QuickHeadline/releases/tag/v0.2.0",
          "name": "QuickHeadline 0.2.0",
          "body": "## 변경\\n- 속도 개선"
        }
        """.data(using: .utf8)!
        let release = try JSONDecoder().decode(GitHubRelease.self, from: json)
        XCTAssertEqual(release.tagName, "v0.2.0")
        XCTAssertEqual(release.name, "QuickHeadline 0.2.0")
        XCTAssertEqual(release.body, "## 변경\n- 속도 개선")
    }

    func testDecodesReleaseWithoutBody() throws {
        let json = """
        {
          "tag_name": "v0.1.0",
          "html_url": "https://example.com",
          "name": null
        }
        """.data(using: .utf8)!
        let release = try JSONDecoder().decode(GitHubRelease.self, from: json)
        XCTAssertNil(release.body)
        XCTAssertNil(release.name)
    }

    func testSettingsDefaultsToWeeklyUpdateCheck() {
        XCTAssertEqual(AppSettings().updateCheckFrequency, .weekly)
        XCTAssertEqual(UpdateCheckFrequency.allCases, [.atLaunch, .daily, .weekly, .never])
    }

    func testSettingsDecodesMissingFrequencyAsWeekly() throws {
        let settings = AppSettings()
        let data = try JSONEncoder().encode(settings)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "updateCheckFrequency")
        let legacy = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacy)
        XCTAssertEqual(decoded.updateCheckFrequency, .weekly)
    }
}
