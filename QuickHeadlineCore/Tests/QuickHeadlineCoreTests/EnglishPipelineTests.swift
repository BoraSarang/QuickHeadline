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

    func testSkipsProperNouns() {
        let terms = GlossaryBuilder.candidates(
            in: "Owen Cooper from Warrington stars in the new Beatles video."
        )
        XCTAssertFalse(terms.contains { ["owen", "cooper", "warrington", "beatles"].contains($0.lowercased()) })
    }

    func testKeepsCommonNouns() {
        let terms = GlossaryBuilder.candidates(in: "The coastal walk passes a ruined lighthouse.")
        XCTAssertTrue(terms.contains { ["coastal", "walk", "lighthouse"].contains($0.lowercased()) })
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

    func testBBCMetadataIsNotBody() {
        let html = """
        <html><body><article>
        <li role="listitem" class="MetadataStripItem">
          <div class="visually-hidden">Published</div>
          <div class="MetadataContent"><time>37 minutes ago</time></div>
        </li>
        <p>Owen Cooper stars in the new music video.</p>
        </article></body></html>
        """
        let article = ArticleExtractor.extract(
            html: html,
            url: URL(string: "https://www.bbc.co.uk/news/articles/example")!
        )
        XCTAssertFalse(article.body.contains("Published"))
        XCTAssertFalse(article.body.contains("37 minutes ago"))
        XCTAssertTrue(article.body.contains("Owen Cooper"))
    }

    func testNPRStoryTextExtraction() {
        let html = """
        <html><body>
        <article class="story"><h1>Header</h1><p>Audio module</p></article>
        <div id="storytext" class="storytext">
          <div class="image"><p>Pilgrims pray in Mecca.</p></div>
          <p>Muslims will soon become the largest religious group.</p>
          <div><p>Christians will be second.</p></div>
        </div>
        <div class="related"><p>Related story teaser.</p></div>
        </body></html>
        """
        let article = ArticleExtractor.extract(
            html: html,
            url: URL(string: "https://www.npr.org/2026/11/19/example")!
        )
        XCTAssertTrue(article.body.contains("largest religious group"))
        XCTAssertTrue(article.body.contains("Christians will be second"))
        XCTAssertFalse(article.body.contains("Audio module"))
        XCTAssertFalse(article.body.contains("Related story teaser"))
    }

    func testNPRTranscriptFallback() {
        let longLine = String(repeating: "This is the full interview transcript with enough detail to read. ", count: 8)
        let html = """
        <html><body>
        <div id="storytext" class="storytext"><p>Short summary only.</p></div>
        <div class="transcript storytext" aria-label="Transcript">
          <p><p>TERRY GROSS, HOST: <p><p>\(longLine)<p><p>GUEST: Thank you for having me.
        </div>
        </body></html>
        """
        let article = ArticleExtractor.extract(
            html: html,
            url: URL(string: "https://www.npr.org/2026/11/19/transcript")!
        )
        XCTAssertTrue(article.body.contains("TERRY GROSS"))
        XCTAssertTrue(article.body.contains("GUEST"))
        XCTAssertFalse(article.body.contains("Short summary only"))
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
            TranslationCache.glossaryKey("lighthouse"): "등대",
            TranslationCache.glossaryKey("sea"): "바다"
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

final class GlossaryRequestTests: XCTestCase {
    func testPromptAsksForContextMeaning() {
        let prompt = TranslationProviderClient.glossaryPrompt(count: 2)
        XCTAssertTrue(prompt.contains("sentence"))
        XCTAssertTrue(prompt.contains("AS USED IN THAT SENTENCE"))
        XCTAssertTrue(prompt.contains("2"))
    }

    func testRequestCarriesTermAndSentence() throws {
        let provider = TranslationProvider(
            name: "test",
            type: .openAICompatible,
            baseURL: "http://127.0.0.1:8792/v1",
            model: "test-model"
        )
        let request = try TranslationProviderClient.makeGlossaryRequest(
            items: [
                GlossaryRequest(term: "lying", sentence: "There is some lying snow."),
                GlossaryRequest(term: "stars", sentence: "Owen Cooper stars in the video.")
            ],
            provider: provider,
            apiKey: ""
        )
        let body = try XCTUnwrap(request.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.count, 2)
        let user = try XCTUnwrap(messages.last?["content"] as? String)
        XCTAssertTrue(user.contains("lying"))
        XCTAssertTrue(user.contains("There is some lying snow."))
        XCTAssertTrue(user.contains("stars"))
    }

    func testGlossaryCacheIsSeparateFromSentences() {
        let translations = [
            TranslationCache.key("lying", language: .english): "거짓말하는",
            TranslationCache.glossaryKey("lying"): "쌓인"
        ]
        XCTAssertEqual(TranslationCache.lookup(translations, text: "lying", language: .english), "거짓말하는")
        XCTAssertEqual(TranslationCache.glossaryLookup(translations, term: "lying"), "쌓인")
        XCTAssertEqual(TranslationCache.glossaryKey("Lying"), TranslationCache.glossaryKey("lying"))
    }
}

final class TranslationPromptTests: XCTestCase {
    func testJapanesePromptKeepsOriginalRules() {
        let prompt = TranslationPrompt.system(language: .japanese, count: 3)
        XCTAssertTrue(prompt.contains("日本語の記事"))
        XCTAssertTrue(prompt.contains("韓国語"))
        XCTAssertTrue(prompt.contains("3"))
        XCTAssertTrue(prompt.contains("translations"))
    }

    func testEnglishPromptKeepsOriginalRules() {
        let prompt = TranslationPrompt.system(language: .english, count: 4)
        XCTAssertTrue(prompt.contains("English articles into Korean"))
        XCTAssertTrue(prompt.contains("translationese"))
        XCTAssertTrue(prompt.contains("4"))
        XCTAssertTrue(prompt.contains("translations"))
    }

    func testCacheKeysAreLanguageScoped() {
        let keyJa = TranslationCache.key("同じ", language: .japanese)
        let keyEn = TranslationCache.key("same", language: .english)
        XCTAssertEqual(keyJa, "ja|同じ")
        XCTAssertEqual(keyEn, "en|same")
        let legacy = ["同じ": "같다"]
        XCTAssertEqual(TranslationCache.lookup(legacy, text: "同じ", language: .japanese), "같다")
        XCTAssertNil(TranslationCache.lookup(legacy, text: "同じ", language: .english))
    }
}

/// 영어 글에 일본어 독음이 붙던 회귀 방지.
/// 예전에는 언어 구분 없이 일본어 토크나이저를 돌려 라틴 문자의
/// LatinTranscription을 히라가나로 바꾼 뒤 한글 발음처럼 표시했다.
final class PronunciationLanguageTests: XCTestCase {
    func testEnglishTokensKeepSurfaceAsReading() {
        let tokens = FuriganaEngine.tokenize("The quiet coastal walk", language: .english)
        XCTAssertFalse(tokens.isEmpty)
        for token in tokens {
            XCTAssertEqual(token.reading, token.surface)
            XCTAssertFalse(token.reading.unicodeScalars.contains { scalar in
                (0x3040...0x30FF).contains(scalar.value)
            }, "영어 토큰에 가나가 섞임: \(token.surface) → \(token.reading)")
        }
    }

    func testEnglishReadingIsEmpty() {
        XCTAssertEqual(FuriganaEngine.reading(for: "The quiet coastal walk", language: .english), "")
        XCTAssertEqual(FuriganaEngine.reading(for: "京都", language: .english), "")
    }

    func testEnglishRubyRunsHaveNoRuby() {
        let runs = FuriganaEngine.rubyRuns(for: "The quiet coastal walk", language: .english)
        XCTAssertEqual(runs.map(\.text).joined(), "The quiet coastal walk")
        XCTAssertTrue(runs.allSatisfy { $0.ruby == nil })
    }

    func testJapaneseStillProducesKanaReading() {
        let tokens = FuriganaEngine.tokenize("京都", language: .japanese)
        XCTAssertTrue(tokens.contains { token in
            token.reading.unicodeScalars.contains { (0x3040...0x30FF).contains($0.value) }
        })
    }
}
