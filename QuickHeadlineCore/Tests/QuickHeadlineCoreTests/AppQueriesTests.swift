import XCTest
@testable import QuickHeadlineCore

final class AppQueriesTests: XCTestCase {
    private func makeArticle(
        title: String = "記事",
        meaning: String = "뜻",
        language: ContentLanguage = .japanese,
        category: String = "일상",
        publishedAt: Date,
        sentences: [Sentence] = []
    ) -> Article {
        Article(
            noteKey: title,
            title: title,
            titleReading: "",
            titleMeaning: meaning,
            author: "작가",
            url: "https://note.com/\(title)",
            publishedAt: publishedAt,
            sentences: sentences,
            category: category,
            language: language
        )
    }

    private func date(_ daysAgo: Double) -> Date {
        Date().addingTimeInterval(-daysAgo * 86_400)
    }

    // MARK: - ArticleQueue

    func testNextArticleStaysInSameLanguageAndSkipsMissingMeaning() {
        let current = makeArticle(title: "a", publishedAt: date(0))
        let olderReady = makeArticle(title: "b", publishedAt: date(1))
        let newerNoMeaning = makeArticle(title: "c", meaning: "", publishedAt: date(-1))
        let otherLanguage = makeArticle(title: "d", language: .english, publishedAt: date(-2))
        let articles = [current, olderReady, newerNoMeaning, otherLanguage]

        XCTAssertEqual(
            ArticleQueue.next(after: current, in: articles)?.id,
            olderReady.id
        )
    }

    func testNextArticleReturnsNilAtEndOfQueue() {
        let newest = makeArticle(title: "a", publishedAt: date(0))
        let oldest = makeArticle(title: "b", publishedAt: date(1))
        XCTAssertNil(ArticleQueue.next(after: oldest, in: [newest, oldest]))
    }

    func testNextArticleFallsBackToFirstWhenCurrentIsGone() {
        let first = makeArticle(title: "a", publishedAt: date(0))
        let second = makeArticle(title: "b", publishedAt: date(1))
        let stranger = makeArticle(title: "x", publishedAt: date(2))
        XCTAssertEqual(
            ArticleQueue.next(after: stranger, in: [second, first])?.id,
            first.id
        )
    }

    func testNextArticleReturnsNilWhenNoCandidates() {
        let article = makeArticle(title: "a", publishedAt: date(0))
        XCTAssertNil(ArticleQueue.next(after: article, in: []))
    }

    // MARK: - ExposurePicker

    func testExposurePrefersCategoryWithMeaning() {
        let categoryMatch = makeArticle(title: "cat", category: "문화", publishedAt: date(2))
        let readyOnly = makeArticle(title: "ready", category: "일상", publishedAt: date(0))
        let picked = ExposurePicker.nextArticle(
            language: .japanese,
            categories: ["문화"],
            articles: [readyOnly, categoryMatch],
            exposures: []
        )
        XCTAssertEqual(picked?.id, categoryMatch.id)
    }

    func testExposureSkipsRecentlyShown() {
        let recent = makeArticle(title: "recent", category: "문화", publishedAt: date(0))
        let older = makeArticle(title: "older", category: "문화", publishedAt: date(1))
        let exposure = ExposureEvent(articleID: recent.id, shownAt: date(0.5))
        let picked = ExposurePicker.nextArticle(
            language: .japanese,
            categories: ["문화"],
            articles: [recent, older],
            exposures: [exposure]
        )
        XCTAssertEqual(picked?.id, older.id)
    }

    func testExposureIgnoresOldExposuresOutsideWindow() {
        let article = makeArticle(title: "a", category: "문화", publishedAt: date(0))
        let exposure = ExposureEvent(articleID: article.id, shownAt: date(30))
        let picked = ExposurePicker.nextArticle(
            language: .japanese,
            categories: ["문화"],
            articles: [article],
            exposures: [exposure]
        )
        XCTAssertEqual(picked?.id, article.id)
    }

    func testExposureReturnsNilWhenNothingMatchesLanguage() {
        let english = makeArticle(title: "e", language: .english, publishedAt: date(0))
        XCTAssertNil(
            ExposurePicker.nextArticle(
                language: .japanese,
                categories: ["일상"],
                articles: [english],
                exposures: []
            )
        )
    }

    // MARK: - CoverageCalculator

    func testCoverageEmptyArticlesIsZero() {
        let summary = CoverageCalculator.summary(articles: [], known: ["あ"])
        XCTAssertEqual(summary.collected, 0)
        XCTAssertEqual(summary.known, 0)
        XCTAssertEqual(summary.percent, 0)
    }

    func testCoverageCountsIntersectionOfAllArticles() {
        let first = makeArticle(
            title: "a",
            publishedAt: date(0),
            sentences: [Sentence(index: 0, text: "あい", reading: "", meaning: "", tokens: [], glossary: [])]
        )
        let second = makeArticle(
            title: "b",
            publishedAt: date(1),
            sentences: [Sentence(index: 0, text: "あう", reading: "", meaning: "", tokens: [], glossary: [])]
        )
        let summary = CoverageCalculator.summary(
            articles: [first, second],
            known: ["あ", "い"]
        )
        XCTAssertEqual(summary.collected, 3)
        XCTAssertEqual(summary.known, 2)
        XCTAssertEqual(summary.percent, 200.0 / 3.0, accuracy: 0.0001)
    }

    // MARK: - CategoryTally

    func testCategoryTallyCountsAndTop() {
        let articles = [
            makeArticle(title: "a", category: "문화", publishedAt: date(0)),
            makeArticle(title: "b", category: "문화", publishedAt: date(1)),
            makeArticle(title: "c", category: "일상", publishedAt: date(2))
        ]
        XCTAssertEqual(CategoryTally.counts(articles: articles), ["문화": 2, "일상": 1])
        XCTAssertEqual(CategoryTally.top(articles: articles), "문화")
    }

    func testCategoryTallyFallbackWhenEmpty() {
        XCTAssertEqual(CategoryTally.top(articles: [], fallback: "—"), "—")
    }
}
