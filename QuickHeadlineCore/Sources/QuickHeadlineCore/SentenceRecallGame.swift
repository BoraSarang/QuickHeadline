import Foundation

/// "어디서 봤더라" — a sentence from a story you read, and four titles.
/// It leans on reading memory rather than language knowledge.
public struct RecallPuzzle: Identifiable, Hashable, Sendable {
    public var id: String { sentenceID.uuidString }
    public var sentenceID: UUID
    public var articleID: UUID
    public var text: String
    public var reading: String
    public var meaning: String
    public var answerTitle: String
    public var choices: [String]
    public var language: ContentLanguage

    public init(
        sentenceID: UUID,
        articleID: UUID,
        text: String,
        reading: String,
        meaning: String,
        answerTitle: String,
        choices: [String],
        language: ContentLanguage
    ) {
        self.sentenceID = sentenceID
        self.articleID = articleID
        self.text = text
        self.reading = reading
        self.meaning = meaning
        self.answerTitle = answerTitle
        self.choices = choices
        self.language = language
    }
}

public enum RecallGenerator {
    /// One right title plus at least two wrong ones.
    public static let minimumArticles = 3
    public static let choiceCount = 4
    public static let limit = 20
    public static let minimumLength = 6
    public static let maximumLength = 60

    public static func puzzles(
        articles: [Article],
        openedArticleIDs: Set<UUID>,
        shuffle: (inout [String]) -> Void = { $0.shuffle() }
    ) -> [RecallPuzzle] {
        let opened = articles
            .filter { openedArticleIDs.contains($0.id) }
            .sorted { $0.fetchedAt > $1.fetchedAt }
        let titles = distinctTitles(from: opened)
        guard titles.count >= minimumArticles else { return [] }

        var puzzles: [RecallPuzzle] = []
        var seenSentences = Set<String>()

        for article in opened {
            guard puzzles.count < limit else { break }
            let others = titles.filter { $0 != article.title }
            guard !others.isEmpty else { continue }
            for sentence in article.sentences {
                guard puzzles.count < limit else { break }
                let text = sentence.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard (minimumLength...maximumLength).contains(text.count) else { continue }
                let key = text.replacingOccurrences(of: " ", with: "")
                guard !key.isEmpty, seenSentences.insert(key).inserted else { continue }

                var choices = [article.title] + Array(others.prefix(choiceCount - 1))
                shuffle(&choices)
                puzzles.append(
                    RecallPuzzle(
                        sentenceID: sentence.id,
                        articleID: article.id,
                        text: sentence.text,
                        reading: sentence.reading,
                        meaning: sentence.meaning,
                        answerTitle: article.title,
                        choices: choices,
                        language: article.language
                    )
                )
            }
        }
        return puzzles
    }

    private static func distinctTitles(from articles: [Article]) -> [String] {
        var seen = Set<String>()
        return articles.compactMap { article in
            let title = article.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, seen.insert(title).inserted else { return nil }
            return title
        }
    }
}

/// One question at a time. Wrong titles stay dimmed, so the reader can try
/// again without the app handing over the answer.
public struct RecallSession: Equatable, Sendable {
    public private(set) var puzzle: RecallPuzzle
    public private(set) var chosen: [String] = []

    public init(puzzle: RecallPuzzle) {
        self.puzzle = puzzle
    }

    public var isComplete: Bool { chosen.contains(puzzle.answerTitle) }
    public func isWrong(_ title: String) -> Bool {
        chosen.contains(title) && title != puzzle.answerTitle
    }

    /// Returns true when the answer is right.
    @discardableResult
    public mutating func choose(_ title: String) -> Bool {
        guard !isComplete,
              puzzle.choices.contains(title),
              !chosen.contains(title) else { return false }
        chosen.append(title)
        return title == puzzle.answerTitle
    }

    public mutating func next(_ next: RecallPuzzle) {
        puzzle = next
        chosen = []
    }
}
