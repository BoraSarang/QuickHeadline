import XCTest
@testable import QuickHeadlineCore

final class IdiomDictionaryTests: XCTestCase {
    private let dictionary = IdiomDictionary(entries: [
        Idiom(term: "頭が下がる", reading: "あたまがさがる", meaning: "존경하는 마음이 들다"),
        Idiom(term: "頭が下がる思い", reading: "あたまがさがるおもい", meaning: "고개가 숙여지는 마음"),
        Idiom(term: "手を貸す", reading: "てをかす", meaning: "손을 빌려주다"),
        Idiom(term: "手を", reading: "てを", meaning: "손을"),
        Idiom(term: "気が付く", reading: "きがつく", meaning: "알아차리다")
    ])

    func testMatchesPlainSentence() {
        let matches = dictionary.matches(in: "彼には頭が下がる。")
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.idiom.term, "頭が下がる")
        XCTAssertEqual(matches.first?.surface, "頭が下がる")
    }

    func testMatchesAcrossWhitespace() {
        let matches = dictionary.matches(in: "頭が　下がる話")
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.surface, "頭が　下がる")
    }

    func testLongestMatchWins() {
        let matches = dictionary.matches(in: "頭が下がる思いだ")
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.idiom.term, "頭が下がる思い")
    }

    func testOverlappingMatchIsSkipped() {
        let matches = dictionary.matches(in: "手を貸す")
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.idiom.term, "手を貸す")
    }

    func testMultipleMatchesKeepTextOrder() {
        let matches = dictionary.matches(in: "気が付くと手を貸すことになった")
        XCTAssertEqual(matches.map(\.idiom.term), ["気が付く", "手を貸す"])
        XCTAssertLessThan(matches[0].range.location, matches[1].range.location)
    }

    func testRangePointsAtOriginalText() {
        let text = "今日は頭が下がる。"
        guard let match = dictionary.matches(in: text).first else {
            return XCTFail("일치하는 관용구가 없다")
        }
        XCTAssertEqual((text as NSString).substring(with: match.range), "頭が下がる")
    }

    func testSameIdiomOncePerSentence() {
        let matches = dictionary.matches(in: "手を貸す。手を貸す。")
        XCTAssertEqual(matches.map(\.idiom.term), ["手を貸す"])
    }

    func testNoMatchReturnsEmpty() {
        XCTAssertTrue(dictionary.matches(in: "今日はいい天気ですね。").isEmpty)
        XCTAssertTrue(dictionary.matches(in: "").isEmpty)
    }

    func testUniqueIdiomsRemovesDuplicates() {
        let idioms = dictionary.uniqueIdioms(in: [
            "頭が下がる。",
            "本当に頭が下がる。",
            "手を貸す。"
        ])
        XCTAssertEqual(idioms.map(\.term), ["頭が下がる", "手を貸す"])
    }

    func testBundledDictionaryLoads() {
        let bundled = IdiomDictionary.bundled()
        XCTAssertFalse(bundled.entries.isEmpty)
        XCTAssertTrue(bundled.entries.contains { $0.term == "頭が下がる" })
    }
}
