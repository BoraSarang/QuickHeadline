import XCTest
@testable import QuickHeadlineCore

final class FloatingLanguageRotationTests: XCTestCase {
    func testStartsWithEnglishThenAlternates() {
        let both: [ContentLanguage] = [.japanese, .english]
        XCTAssertEqual(FloatingLanguageRotation.next(after: nil, among: both), .english)
        XCTAssertEqual(FloatingLanguageRotation.next(after: .english, among: both), .japanese)
        XCTAssertEqual(FloatingLanguageRotation.next(after: .japanese, among: both), .english)
    }

    func testKeepsSingleEnabledLanguage() {
        XCTAssertEqual(FloatingLanguageRotation.next(after: nil, among: [.japanese]), .japanese)
        XCTAssertEqual(FloatingLanguageRotation.next(after: .english, among: [.japanese]), .japanese)
        XCTAssertEqual(FloatingLanguageRotation.next(after: nil, among: [.english]), .english)
    }

    func testIgnoresLanguageThatIsNoLongerEnabled() {
        XCTAssertEqual(FloatingLanguageRotation.next(after: .english, among: [.japanese]), .japanese)
    }

    func testNoLanguagesReturnsNil() {
        XCTAssertNil(FloatingLanguageRotation.next(after: .english, among: []))
    }

    func testRotationModeMatchesNext() {
        let both: [ContentLanguage] = [.japanese, .english]
        XCTAssertEqual(
            FloatingLanguageRotation.choose(mode: .rotation, after: .english, among: both),
            .japanese
        )
        XCTAssertEqual(
            FloatingLanguageRotation.choose(mode: .rotation, after: .japanese, among: both),
            .english
        )
    }

    func testRandomModeNeverRepeatsWhenBothAreEnabled() {
        let both: [ContentLanguage] = [.japanese, .english]
        for _ in 0..<20 {
            let picked = FloatingLanguageRotation.choose(mode: .random, after: .english, among: both)
            XCTAssertEqual(picked, .japanese)
        }
        for _ in 0..<20 {
            let picked = FloatingLanguageRotation.choose(mode: .random, after: .japanese, among: both)
            XCTAssertEqual(picked, .english)
        }
    }

    func testRandomModeKeepsSingleLanguage() {
        XCTAssertEqual(
            FloatingLanguageRotation.choose(mode: .random, after: .english, among: [.japanese]),
            .japanese
        )
        XCTAssertNil(FloatingLanguageRotation.choose(mode: .random, after: .english, among: []))
    }
}
