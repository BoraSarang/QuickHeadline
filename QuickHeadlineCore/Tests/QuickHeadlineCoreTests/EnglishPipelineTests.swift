import XCTest
@testable import QuickHeadlineCore

final class GlossaryBuilderTests: XCTestCase {
    func testPicksContentWords() {
        let terms = GlossaryBuilder.candidates(in: "The coastal walk passes a ruined lighthouse at sunset.")
        XCTAssertFalse(terms.isEmpty)
        XCTAssertLessThanOrEqual(terms.count, 3)
        XCTAssertFalse(terms.contains { $0.lowercased() == "the" })
        XCTAssertTrue(terms.contains { $0.lowercased() == "coastal" || $0.lowercased() == "walk" || $0.lowercased() == "lighthouse" })
    }

    func testSkipsStopWordsAndShortWords() {
        let terms = GlossaryBuilder.candidates(in: "It is a day for the two of us to go.")
        XCTAssertTrue(terms.isEmpty)
    }

    func testRespectsLimit() {
        let terms = GlossaryBuilder.candidates(in: "Mountain rivers carry cold water through ancient valleys.", limit: 2)
        XCTAssertLessThanOrEqual(terms.count, 2)
    }
}

final class SourceURLParserTests: XCTestCase {
    func testGuardianFeed() {
        let parsed = SourceURLParser.parse("https://www.theguardian.com/travel/rss")
        XCTAssertEqual(parsed?.kind, .feed)
        XCTAssertEqual(parsed?.language, .english)
        XCTAssertEqual(parsed?.suggestedTitle, "The Guardian Travel")
        XCTAssertEqual(parsed?.suggestedCategory, "Travel")
    }

    func testBBCFeed() {
        let parsed = SourceURLParser.parse("https://feeds.bbci.co.uk/news/entertainment_and_arts/rss.xml")
        XCTAssertEqual(parsed?.kind, .feed)
        XCTAssertEqual(parsed?.language, .english)
        XCTAssertEqual(parsed?.suggestedTitle, "BBC Entertainment & Arts")
        XCTAssertEqual(parsed?.suggestedCategory, "Culture")
    }

    func testNPRFeed() {
        let parsed = SourceURLParser.parse("feeds.npr.org/1008/rss.xml")
        XCTAssertEqual(parsed?.kind, .feed)
        XCTAssertEqual(parsed?.suggestedCategory, "Culture")
    }

    func testEnglishArticle() {
        let parsed = SourceURLParser.parse("https://www.theguardian.com/travel/2026/nov/20/a-walk-by-the-sea")
        XCTAssertEqual(parsed?.kind, .article)
        XCTAssertEqual(parsed?.language, .english)
    }

    func testNoteKeepsJapanese() {
        let parsed = SourceURLParser.parse("https://note.com/haruka")
        XCTAssertEqual(parsed?.kind, .creator)
        XCTAssertEqual(parsed?.language, .japanese)
        XCTAssertEqual(parsed?.rssURL?.absoluteString, "https://note.com/haruka/rss")
    }

    func testRejectsGarbage() {
        XCTAssertNil(SourceURLParser.parse("   "))
        XCTAssertNil(SourceURLParser.parse("not a url"))
    }
}

final class EnglishPipelineTests: XCTestCase {
    func testAtomFeed() {
        let xml = """
        <?xml version="1.0" encoding="utf-8"?>
        <feed xmlns="http://www.w3.org/2005/Atom">
          <title>Example</title>
          <entry>
            <title>Coastal walks for autumn</title>
            <link rel="alternate" href="https://example.com/walks"/>
            <published>2026-11-19T11:00:00Z</published>
            <summary>Short routes by the sea.</summary>
            <author><name>Jane Doe</name></author>
          </entry>
        </feed>
        """
        let items = RSSParser.parse(data: Data(xml.utf8))
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].title, "Coastal walks for autumn")
        XCTAssertEqual(items[0].link, "https://example.com/walks")
        XCTAssertEqual(items[0].creator, "Jane Doe")
    }

    func testNewsArticleExtraction() {
        let html = """
        <html><head>
        <meta property="og:title" content="A walk by the sea | Travel | The Guardian">
        <meta property="og:description" content="Short routes for autumn.">
        <script type="application/ld+json">
        {"@context":"https://schema.org","@type":"NewsArticle",
         "headline":"A walk by the sea",
         "author":[{"@type":"Person","name":"Jane Doe"}],
         "datePublished":"2026-11-19T11:00:00Z",
         "image":{"url":"https://example.com/sea.jpg"}}
        </script></head>
        <body>
        <nav>Home Travel Culture</nav>
        <article>
          <h1>A walk by the sea</h1>
          <p>The path follows the cliff for three miles. Bring sturdy shoes and a warm layer.</p>
          <p>At the end of the walk, a small pub serves soup and bread.</p>
          <aside>Sign up for our newsletter</aside>
        </article>
        </body></html>
        """
        let article = ArticleExtractor.extract(html: html, url: URL(string: "https://www.theguardian.com/travel/2026/nov/20/a-walk-by-the-sea")!)
        XCTAssertEqual(article.title, "A walk by the sea")
        XCTAssertEqual(article.author, "Jane Doe")
        XCTAssertEqual(article.imageURL, "https://example.com/sea.jpg")
        XCTAssertTrue(article.body.contains("sturdy shoes"))
        XCTAssertTrue(article.body.contains("small pub"))
        XCTAssertFalse(article.body.contains("Home Travel Culture"))
    }

    func testContentKeyIsStableAndDropsQuery() {
        let a = URL(string: "https://www.theguardian.com/travel/2026/nov/20/a-walk?ref=abc")!
        let b = URL(string: "https://www.theguardian.com/travel/2026/nov/20/a-walk?ref=xyz")!
        let c = URL(string: "https://www.theguardian.com/travel/2026/nov/21/another")!
        XCTAssertEqual(ArticleFactory.noteKey(from: a), ArticleFactory.noteKey(from: b))
        XCTAssertNotEqual(ArticleFactory.noteKey(from: a), ArticleFactory.noteKey(from: c))
    }

    func testNoteKeyKeepsLegacyShape() {
        let url = URL(string: "https://note.com/haruka/n/nabc123")!
        XCTAssertEqual(ArticleFactory.noteKey(from: url), "nabc123")
    }

    func testEnglishGlossaryAppliesFromCache() {
        var article = Article(
            noteKey: "en-2",
            title: "A walk by the sea",
            titleReading: "",
            titleMeaning: "",
            author: "Guardian",
            url: "https://example.com/walk",
            publishedAt: Date(),
            sentences: [Sentence(index: 0, text: "A lighthouse stands above the sea.", reading: "", meaning: "")],
            category: "Travel",
            language: .english
        )
        article.sentences[0].glossary = []
        let cache = [
            TranslationCache.key("A lighthouse stands above the sea.", language: .english): "등대가 바다 위에 서 있다.",
            TranslationCache.key("lighthouse", language: .english): "등대",
            TranslationCache.key("sea", language: .english): "바다"
        ]
        let translated = ArticleFactory.applyingTranslations(article, translations: cache)
        XCTAssertEqual(translated.sentences[0].meaning, "등대가 바다 위에 서 있다.")
        let glossed = ArticleFactory.applyingGlossary(translated, translations: cache)
        XCTAssertFalse(glossed.sentences[0].glossary.isEmpty)
        XCTAssertTrue(glossed.sentences[0].glossary.contains { $0.term == "lighthouse" && $0.meaning == "등대" })
    }

    func testJapaneseArticleSkipsGlossary() {
        let article = SampleContent.makeArticles()[0]
        let glossed = ArticleFactory.applyingGlossary(article, translations: [:])
        XCTAssertTrue(glossed.sentences.allSatisfy { $0.glossary.isEmpty })
    }
}
