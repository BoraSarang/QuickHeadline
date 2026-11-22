import Foundation

/// "틀린 글자 찾기" — one character in a sentence you read has been swapped
/// for a look-alike. Find the cell that changed.
public struct SpotPuzzle: Identifiable, Hashable, Sendable {
    public var id: String { sentenceID.uuidString }
    public var sentenceID: UUID
    public var articleID: UUID
    public var articleTitle: String
    public var original: String
    public var shown: String
    public var cells: [String]
    public var wrongIndex: Int
    public var reading: String
    public var meaning: String
    public var language: ContentLanguage

    public init(
        sentenceID: UUID,
        articleID: UUID,
        articleTitle: String,
        original: String,
        shown: String,
        cells: [String],
        wrongIndex: Int,
        reading: String,
        meaning: String,
        language: ContentLanguage
    ) {
        self.sentenceID = sentenceID
        self.articleID = articleID
        self.articleTitle = articleTitle
        self.original = original
        self.shown = shown
        self.cells = cells
        self.wrongIndex = wrongIndex
        self.reading = reading
        self.meaning = meaning
        self.language = language
    }

    /// The character that was replaced, for the completion card.
    public var originalCharacter: String {
        let characters = Array(original)
        guard characters.indices.contains(wrongIndex) else { return "" }
        return String(characters[wrongIndex])
    }
}

public enum SpotGenerator {
    public static let limit = 12
    public static let minimumLength = 10
    public static let maximumLength = 60

    /// Look-alike kana. Each pair is swapped only for a character the reader
    /// already met, so the change stays a shape problem, not a knowledge test.
    public static let confusables: [Character: [Character]] = [
        "あ": ["お"], "お": ["あ"],
        "い": ["り"], "り": ["い"],
        "き": ["さ"], "さ": ["き"],
        "す": ["む"], "む": ["す"],
        "ぬ": ["め"], "め": ["ぬ"],
        "ね": ["れ"], "れ": ["ね"],
        "は": ["ほ"], "ほ": ["は"],
        "た": ["な"], "な": ["た"],
        "ち": ["ら"], "ら": ["ち"],
        "る": ["ろ"], "ろ": ["る"],
        "わ": ["ね"],
        "シ": ["ツ"], "ツ": ["シ"],
        "ソ": ["ン"], "ン": ["ソ"],
        "ク": ["ケ"], "ケ": ["ク"],
        "チ": ["テ"], "テ": ["チ"],
        "ナ": ["メ"], "メ": ["ナ"]
    ]

    public static func puzzles(
        articles: [Article],
        openedArticleIDs: Set<UUID>,
        pick: ([Int]) -> Int? = { $0.randomElement() },
        replace: ([Character]) -> Character? = { $0.randomElement() }
    ) -> [SpotPuzzle] {
        var puzzles: [SpotPuzzle] = []
        var seen = Set<String>()

        for article in articles where openedArticleIDs.contains(article.id) {
            guard puzzles.count < limit else { break }
            guard article.language == .japanese else { continue }
            for sentence in article.sentences {
                guard puzzles.count < limit else { break }
                guard let puzzle = makePuzzle(
                    from: sentence,
                    article: article,
                    pick: pick,
                    replace: replace
                ) else { continue }
                let key = puzzle.original.replacingOccurrences(of: " ", with: "")
                guard seen.insert(key).inserted else { continue }
                puzzles.append(puzzle)
            }
        }
        return puzzles
    }

    public static func makePuzzle(
        from sentence: Sentence,
        article: Article,
        pick: ([Int]) -> Int? = { $0.randomElement() },
        replace: ([Character]) -> Character? = { $0.randomElement() }
    ) -> SpotPuzzle? {
        let text = sentence.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let characters = Array(text)
        guard (minimumLength...maximumLength).contains(characters.count) else { return nil }

        let candidates = characters.indices.filter { index in
            guard index > 0, index < characters.count - 1 else { return false }
            guard let swaps = confusables[characters[index]] else { return false }
            return !swaps.isEmpty
        }
        guard let index = pick(candidates),
              characters.indices.contains(index),
              let swaps = confusables[characters[index]],
              let replacement = replace(swaps) else { return nil }

        var changed = characters
        changed[index] = replacement
        let shown = String(changed)

        return SpotPuzzle(
            sentenceID: sentence.id,
            articleID: article.id,
            articleTitle: article.title,
            original: text,
            shown: shown,
            cells: changed.map(String.init),
            wrongIndex: index,
            reading: sentence.reading,
            meaning: sentence.meaning,
            language: article.language
        )
    }
}

public struct SpotSession: Equatable, Sendable {
    public private(set) var puzzle: SpotPuzzle
    public private(set) var misses: Set<Int> = []
    public private(set) var isComplete = false

    public init(puzzle: SpotPuzzle) {
        self.puzzle = puzzle
    }

    /// Returns true when the tapped cell is the changed one.
    @discardableResult
    public mutating func choose(_ index: Int) -> Bool {
        guard !isComplete else { return false }
        guard puzzle.cells.indices.contains(index) else { return false }
        if index == puzzle.wrongIndex {
            isComplete = true
            return true
        }
        misses.insert(index)
        return false
    }

    public mutating func next(_ next: SpotPuzzle) {
        puzzle = next
        misses = []
        isComplete = false
    }
}
