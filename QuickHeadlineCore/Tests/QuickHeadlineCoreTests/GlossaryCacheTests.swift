import XCTest
@testable import QuickHeadlineCore

/// 리더를 열 때 `NLTagger`를 다시 돌리지 않도록 glossary 후보를 캐시하는 경로.
final class GlossaryCacheTests: XCTestCase {
    func testCachedTermIsNotMissing() {
        let translations = [TranslationCache.glossaryKey("reading"): "독서"]
        XCTAssertFalse(TranslationCache.hasMissingGlossary(["reading"], translations: translations))
    }

    func testUncachedTermIsMissing() {
        let translations = [TranslationCache.glossaryKey("reading"): "독서"]
        XCTAssertTrue(
            TranslationCache.hasMissingGlossary(["reading", "novel"], translations: translations)
        )
    }

    func testLookupIgnoresCaseLikeTheCacheKey() {
        let translations = [TranslationCache.glossaryKey("reading"): "독서"]
        XCTAssertFalse(TranslationCache.hasMissingGlossary(["Reading"], translations: translations))
    }

    func testEmptyTermsNeedNothing() {
        XCTAssertFalse(TranslationCache.hasMissingGlossary([], translations: [:]))
    }
}
