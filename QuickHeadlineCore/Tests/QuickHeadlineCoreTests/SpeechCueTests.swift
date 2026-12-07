import XCTest
@testable import QuickHeadlineCore

final class SpeechCueTests: XCTestCase {
    func testCueMapperMatchesWordsInOrder() {
        let text = "The quick brown fox."
        let cues = [
            SpeechCue(start: 0.0, end: 0.2, text: "The"),
            SpeechCue(start: 0.2, end: 0.5, text: "quick"),
            SpeechCue(start: 0.5, end: 0.8, text: "brown"),
            SpeechCue(start: 0.8, end: 1.0, text: "fox")
        ]
        let ranges = SpeechCueMapper.ranges(cues: cues, in: text)
        let string = text as NSString
        XCTAssertEqual(ranges.compactMap { $0 }.map { string.substring(with: $0) },
                       ["The", "quick", "brown", "fox"])
    }

    func testCueMapperFallsBackToWhitespaceInsensitiveMatch() {
        let text = "hello world"
        let cues = [SpeechCue(start: 0, end: 1, text: "helloworld")]
        let ranges = SpeechCueMapper.ranges(cues: cues, in: text)
        XCTAssertEqual(ranges.first??.location, 0)
        XCTAssertEqual(ranges.first??.length, (text as NSString).length)
    }

    func testCueMapperContinuesAfterUnknownCue() {
        let text = "one two three"
        let cues = [
            SpeechCue(start: 0, end: 1, text: "one"),
            SpeechCue(start: 1, end: 2, text: "nope"),
            SpeechCue(start: 2, end: 3, text: "three")
        ]
        let ranges = SpeechCueMapper.ranges(cues: cues, in: text)
        XCTAssertNotNil(ranges[0])
        XCTAssertNil(ranges[1])
        XCTAssertEqual((text as NSString).substring(with: ranges[2]!), "three")
    }

    func testCueMapperJapanesePunctuation() {
        let text = "私は猫が好きです。"
        let cues = [
            SpeechCue(start: 0, end: 0.4, text: "私は"),
            SpeechCue(start: 0.4, end: 0.8, text: "猫が"),
            SpeechCue(start: 0.8, end: 1.4, text: "好きです")
        ]
        let ranges = SpeechCueMapper.ranges(cues: cues, in: text)
        let string = text as NSString
        XCTAssertEqual(ranges[0].map { string.substring(with: $0) }, "私は")
        XCTAssertEqual(ranges[1].map { string.substring(with: $0) }, "猫が")
        XCTAssertEqual(ranges[2].map { string.substring(with: $0) }, "好きです")
    }

    func testTokenRangesAlignWhenTextHasNoSpaces() {
        let text = "私は猫が好きです。"
        let tokens = [
            Token(surface: "私", reading: "わたし"),
            Token(surface: "は", reading: "は"),
            Token(surface: "猫", reading: "ねこ"),
            Token(surface: "が", reading: "が"),
            Token(surface: "好き", reading: "すき"),
            Token(surface: "です", reading: "です"),
            Token(surface: "。", reading: "。")
        ]
        let ranges = SpeechCueMapper.tokenRanges(in: text, tokens: tokens)
        let string = text as NSString
        XCTAssertEqual(ranges.map { string.substring(with: $0) }, tokens.map(\.surface))
    }

    func testTokenRangesSkipSpacesInEnglish() {
        let text = "The quick brown"
        let tokens = [
            Token(surface: "The", reading: "The"),
            Token(surface: "quick", reading: "quick"),
            Token(surface: "brown", reading: "brown")
        ]
        let ranges = SpeechCueMapper.tokenRanges(in: text, tokens: tokens)
        let string = text as NSString
        XCTAssertEqual(ranges.map { string.substring(with: $0) }, ["The", "quick", "brown"])
        XCTAssertEqual(ranges.map(\.location), [0, 4, 10])
    }

    /// Edge 는 `はし` + `゙め`처럼 결합 문자를 단어 중간에서 쪼개 보내기도 한다.
    func testCueMapperJoinsSplitCombiningMark() {
        let text = "はじめ"
        let cues = [
            SpeechCue(start: 0, end: 0.4, text: "はし"),
            SpeechCue(start: 0.4, end: 0.8, text: "\u{3099}め")
        ]
        let ranges = SpeechCueMapper.ranges(cues: cues, in: text)
        let string = text as NSString
        XCTAssertEqual(ranges.compactMap { $0 }.map { string.substring(with: $0) },
                       ["はじ", "め"])
    }

    /// WordBoundary 표기가 청취음(`て`/`た`)으로 바뀌어도 원문 범위를 찾아야 한다.
    func testCueMapperIgnoresVoicingMismatch() {
        let text = "セールで家電を買いかけたら"
        let cues = ["セール", "て", "家電", "を", "買い", "かけ", "たら"]
            .enumerated()
            .map { SpeechCue(start: Double($0.offset), end: Double($0.offset) + 0.5, text: $0.element) }
        let ranges = SpeechCueMapper.ranges(cues: cues, in: text)
        let string = text as NSString
        XCTAssertEqual(ranges.compactMap { $0 }.map { string.substring(with: $0) },
                       ["セール", "で", "家電", "を", "買い", "かけ", "たら"])
    }

    /// 작은 가나 표기 차이(`っ`/`つ`)도 같은 글자로 본다.
    func testCueMapperFoldsSmallKana() {
        let text = "ちょっと待って"
        let cues = [SpeechCue(start: 0, end: 1, text: "ちよつと")]
        let ranges = SpeechCueMapper.ranges(cues: cues, in: text)
        XCTAssertEqual(ranges.first?.map { (text as NSString).substring(with: $0) }, "ちょっと")
    }

    func testTokenRangesNormalizeSplitCombiningMark() {
        let text = "はじめ"
        let tokens = [
            Token(surface: "はし", reading: "はし"),
            Token(surface: "\u{3099}め", reading: "め")
        ]
        let ranges = SpeechCueMapper.tokenRanges(in: text, tokens: tokens)
        let string = text as NSString
        XCTAssertEqual(ranges.map { string.substring(with: $0) }, ["はじ", "め"])
    }

    func testTimingJSONDecodesSidecarShape() throws {
        let json = """
        {"cues":[{"start":0.12,"end":0.34,"text":"こんにちは"}]}
        """
        let timing = try JSONDecoder().decode(SpeechTiming.self, from: Data(json.utf8))
        XCTAssertEqual(timing.cues.count, 1)
        XCTAssertEqual(timing.cues[0].text, "こんにちは")
        XCTAssertEqual(timing.cues[0].start, 0.12, accuracy: 0.0001)
        XCTAssertEqual(timing.cues[0].end, 0.34, accuracy: 0.0001)
    }

    func testEdgeHelperScriptIsBundled() throws {
        let url = try XCTUnwrap(EdgeTTS.helperPath())
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int ?? 0
        XCTAssertGreaterThan(size, 0)
    }

    /// edge-tts 기본값은 SentenceBoundary라 단어 cue가 오지 않는다.
    func testEdgeHelperRequestsWordBoundary() throws {
        let url = try XCTUnwrap(EdgeTTS.helperPath())
        let script = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(script.contains("boundary=\"WordBoundary\""))
    }
}
