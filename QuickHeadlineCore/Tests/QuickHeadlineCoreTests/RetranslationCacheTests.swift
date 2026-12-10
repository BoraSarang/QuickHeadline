import XCTest
@testable import QuickHeadlineCore

/// 리더의 '다시 번역'이 한 글의 캐시만 골라 지우는지 확인한다.
final class RetranslationCacheTests: XCTestCase {
    func testEnglishKeysCoverTitleSentencesAndGlossary() {
        let keys = TranslationCache.articleCacheKeys(
            title: "A quiet morning",
            sentences: ["The sun rose.", "Birds sang."],
            glossaryTerms: ["rose", "sang"],
            language: .english
        )

        XCTAssertTrue(keys.contains(TranslationCache.key("A quiet morning", language: .english)))
        XCTAssertTrue(keys.contains(TranslationCache.key("The sun rose.", language: .english)))
        XCTAssertTrue(keys.contains(TranslationCache.key("Birds sang.", language: .english)))
        XCTAssertTrue(keys.contains(TranslationCache.glossaryKey("rose")))
        XCTAssertTrue(keys.contains(TranslationCache.glossaryKey("sang")))
    }

    func testEnglishKeysLeaveOtherLanguagesAndArticlesAlone() {
        let keys = Set(
            TranslationCache.articleCacheKeys(
                title: "A quiet morning",
                sentences: ["The sun rose."],
                glossaryTerms: ["rose"],
                language: .english
            )
        )

        XCTAssertFalse(keys.contains(TranslationCache.key("静かな朝", language: .japanese)))
        XCTAssertFalse(keys.contains(TranslationCache.key("別の記事", language: .english)))
        XCTAssertFalse(keys.contains(TranslationCache.glossaryKey("morning")))
    }

    func testJapaneseKeysAlsoCoverLegacyUnprefixedCache() {
        let keys = TranslationCache.articleCacheKeys(
            title: "静かな朝",
            sentences: ["太陽が昇った。"],
            glossaryTerms: ["朝"],
            language: .japanese
        )

        XCTAssertTrue(keys.contains(TranslationCache.key("静かな朝", language: .japanese)))
        XCTAssertTrue(keys.contains(TranslationCache.key("太陽が昇った。", language: .japanese)))
        // 예전 캐시 키. lookup이 이 키로도 찾으므로 함께 지워야 한다.
        XCTAssertTrue(keys.contains("静かな朝"))
        XCTAssertTrue(keys.contains("太陽が昇った。"))
        // 일본어 글은 glossary 캐시를 쓰지 않는다.
        XCTAssertFalse(keys.contains(TranslationCache.glossaryKey("朝")))
    }

    func testRemovingKeysOnlyClearsTheRetranslatedArticle() {
        var translations = [
            TranslationCache.key("A quiet morning", language: .english): "고요한 아침",
            TranslationCache.key("The sun rose.", language: .english): "해가 떴다.",
            TranslationCache.glossaryKey("rose"): "장미",
            TranslationCache.key("Other title", language: .english): "다른 글",
            TranslationCache.key("静かな朝", language: .japanese): "고요한 아침"
        ]

        let keys = TranslationCache.articleCacheKeys(
            title: "A quiet morning",
            sentences: ["The sun rose."],
            glossaryTerms: ["rose"],
            language: .english
        )
        for key in keys {
            translations.removeValue(forKey: key)
        }

        XCTAssertEqual(translations.count, 2)
        XCTAssertEqual(translations[TranslationCache.key("Other title", language: .english)], "다른 글")
        XCTAssertEqual(translations[TranslationCache.key("静かな朝", language: .japanese)], "고요한 아침")
    }
}
