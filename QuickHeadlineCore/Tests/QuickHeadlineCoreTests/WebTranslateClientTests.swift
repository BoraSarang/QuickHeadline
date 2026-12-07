import XCTest
@testable import QuickHeadlineCore

final class WebTranslateClientTests: XCTestCase {
    // MARK: - 공급자 타입

    func testWebProviderTypesNeedNoConfiguration() {
        for type in [TranslationProviderType.googleWeb, .edgeWeb, .papagoWeb] {
            let provider = TranslationProvider(name: type.rawValue, type: type)
            XCTAssertTrue(type.isWebEngine)
            XCTAssertFalse(type.needsBaseURL)
            XCTAssertFalse(type.needsModel)
            XCTAssertFalse(type.needsAPIKey)
            XCTAssertTrue(provider.isConfigured)
            XCTAssertNil(TranslationEndpoint.chat(for: provider))
            XCTAssertNil(TranslationEndpoint.models(for: provider))
        }
    }

    func testWebEngineMapping() {
        XCTAssertEqual(TranslationProviderType.googleWeb.webEngine, .google)
        XCTAssertEqual(TranslationProviderType.edgeWeb.webEngine, .edge)
        XCTAssertEqual(TranslationProviderType.papagoWeb.webEngine, .papago)
        XCTAssertNil(TranslationProviderType.appleFM.webEngine)
        XCTAssertNil(TranslationProviderType.ollama.webEngine)
        XCTAssertNil(TranslationProviderType.openAICompatible.webEngine)
    }

    func testNewProviderNamesAndKeepsDefaults() {
        var existing: [TranslationProvider] = []
        let first = TranslationProvider.newProvider(type: .googleWeb, existing: existing)
        XCTAssertEqual(first.name, "구글 웹 번역")
        XCTAssertTrue(first.baseURL.isEmpty)
        XCTAssertTrue(first.model.isEmpty)
        XCTAssertTrue(first.secretID.isEmpty)
        XCTAssertTrue(first.enabled)

        existing.append(first)
        let second = TranslationProvider.newProvider(type: .googleWeb, existing: existing)
        XCTAssertEqual(second.name, "구글 웹 번역 2")
        XCTAssertNotEqual(first.id, second.id)
    }

    // MARK: - 구글 파서

    func testParseGoogleKeepsOrderAndSkipsKorean() throws {
        let payload = try JSONSerialization.data(withJSONObject: [
            ["안녕하세요", "en"],
            ["이미 한국어", "ko"],
            ["", "en"]
        ])
        let parsed = WebTranslateClient.parseGoogle(payload, texts: ["Hello", "그대로", "Blank"])
        XCTAssertEqual(parsed, ["안녕하세요", "그대로", "Blank"])
    }

    func testParseGoogleAcceptsScalarItemsAndRejectsCountMismatch() throws {
        let scalar = try JSONSerialization.data(withJSONObject: ["번역", "둘째"])
        XCTAssertEqual(WebTranslateClient.parseGoogle(scalar, texts: ["one", "two"]),
                       ["번역", "둘째"])

        let short = try JSONSerialization.data(withJSONObject: ["하나"])
        XCTAssertNil(WebTranslateClient.parseGoogle(short, texts: ["one", "two"]))
    }

    // MARK: - 엣지 파서

    func testParseEdgeReadsTranslationObjects() throws {
        let payload = try JSONSerialization.data(withJSONObject: [
            ["translations": [["text": "첫 문단"]]],
            ["translations": [["text": ""]]]
        ])
        XCTAssertEqual(WebTranslateClient.parseEdge(payload, texts: ["First", "Second"]),
                       ["첫 문단", "Second"])
    }

    func testParseEdgeAcceptsSingleObject() throws {
        let payload = try JSONSerialization.data(withJSONObject: [
            "translations": [["text": "한 문단"]]
        ])
        XCTAssertEqual(WebTranslateClient.parseEdge(payload, texts: ["One"]), ["한 문단"])
    }

    func testParseEdgeRejectsMalformedPayload() throws {
        let payload = try JSONSerialization.data(withJSONObject: ["unexpected"])
        XCTAssertNil(WebTranslateClient.parseEdge(payload, texts: ["One", "Two"]))
    }

    // MARK: - 파파고 분할

    func testSplitParagraphsCollapsesBlankLines() {
        XCTAssertEqual(
            WebTranslateClient.splitParagraphs("첫째\n\n\n둘째\n\n셋째"),
            ["첫째", "둘째", "셋째"]
        )
        XCTAssertEqual(WebTranslateClient.splitParagraphs("하나"), ["하나"])
    }

    func testMergedKeepsOriginalsForEmptyValuesAndIgnoresOverflow() {
        let merged = WebTranslateClient.merged(
            ["번역", "   ", "셋째", "넷째"],
            originals: ["one", "two", "three"]
        )
        XCTAssertEqual(merged, ["번역", "two", "셋째"])
    }

    // MARK: - 오류

    func testGlossaryRejectsWebProviderBeforeNetwork() async {
        let provider = TranslationProvider(name: "Papago", type: .papagoWeb)
        let request = GlossaryRequest(term: "hello", sentence: "Hello there.")
        do {
            _ = try await TranslationProviderClient().translateGlossary(
                [request],
                provider: provider,
                apiKey: ""
            )
            XCTFail("웹 공급자는 단어 뜻 번역을 지원하지 않아야 합니다.")
        } catch {
            XCTAssertEqual(error as? TranslationProviderError, .notConfigured)
        }
    }
}
