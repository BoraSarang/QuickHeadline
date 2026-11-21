import XCTest
@testable import QuickHeadlineCore

final class EdgeTTSTests: XCTestCase {
    func testRateMapping() {
        XCTAssertEqual(EdgeTTS.ratePercent(0.8), -20)
        XCTAssertEqual(EdgeTTS.ratePercent(1.0), 0)
        XCTAssertEqual(EdgeTTS.ratePercent(1.2), 20)
        // 5% 단위로 반올림하고 ±50%를 넘지 않는다.
        XCTAssertEqual(EdgeTTS.ratePercent(1.13), 15)
        XCTAssertEqual(EdgeTTS.ratePercent(0.2), -50)
        XCTAssertEqual(EdgeTTS.ratePercent(2.0), 50)
    }

    func testRateArgumentAlwaysCarriesSign() {
        XCTAssertEqual(EdgeTTS.rateArgument(-20), "-20%")
        XCTAssertEqual(EdgeTTS.rateArgument(0), "+0%")
        XCTAssertEqual(EdgeTTS.rateArgument(20), "+20%")
    }

    func testArgumentsUseEqualsForNegativeRate() {
        let args = EdgeTTS.arguments(
            text: "hello",
            voice: "en-US-AriaNeural",
            ratePercent: -20,
            outputPath: "/tmp/a.mp3"
        )
        XCTAssertTrue(args.contains("--rate=-20%"))
        XCTAssertFalse(args.contains("--rate"))
        XCTAssertTrue(args.contains("--no-progress"))
        XCTAssertEqual(args.first, "--voice")
        XCTAssertTrue(args.contains("/tmp/a.mp3"))
    }

    func testTimeoutErrorHasCode() {
        XCTAssertEqual(EdgeTTSError.timeout.code, "E-MACOS-AUDIO-0105")
        XCTAssertEqual(EdgeTTSError.timeout.errorDescription, "Edge TTS 응답이 없어요.")
    }

    func testCacheKeyIsStableAndScoped() {
        let a = EdgeTTS.cacheKey(text: "こんにちは", voice: "ja-JP-NanamiNeural", ratePercent: 0)
        let b = EdgeTTS.cacheKey(text: "こんにちは", voice: "ja-JP-NanamiNeural", ratePercent: 0)
        let c = EdgeTTS.cacheKey(text: "こんにちは", voice: "ja-JP-NanamiNeural", ratePercent: 20)
        let d = EdgeTTS.cacheKey(text: "こんにちは", voice: "ja-JP-KeitaNeural", ratePercent: 0)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
        XCTAssertNotEqual(a, d)
        XCTAssertEqual(a.count, 64)
    }

    func testVoiceCatalogCoversBothLanguages() {
        XCTAssertFalse(EdgeTTS.voices(for: .japanese).isEmpty)
        XCTAssertFalse(EdgeTTS.voices(for: .english).isEmpty)
        XCTAssertTrue(EdgeTTS.voices(for: .japanese).allSatisfy { $0.language.hasPrefix("ja") })
        XCTAssertTrue(EdgeTTS.voices(for: .english).allSatisfy { $0.language.hasPrefix("en") })
        XCTAssertEqual(EdgeTTS.defaultVoice(for: .japanese), "ja-JP-NanamiNeural")
        XCTAssertEqual(EdgeTTS.defaultVoice(for: .english), "en-US-AriaNeural")
    }
}
