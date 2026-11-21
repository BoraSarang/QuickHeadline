import Foundation

// MARK: - Puzzle

public enum HiddenFindKind: String, Hashable, Sendable {
    case kana
    case word
}

public struct HiddenFindPuzzle: Identifiable, Hashable, Sendable {
    public var id: String { articleID.uuidString + "|" + target + "|" + text.prefix(24) }
    public var articleID: UUID
    public var articleTitle: String
    public var text: String
    public var language: ContentLanguage
    public var target: String
    public var targetKind: HiddenFindKind
    public var targetReading: String
    public var occurrenceCount: Int

    public init(
        articleID: UUID,
        articleTitle: String,
        text: String,
        language: ContentLanguage,
        target: String,
        targetKind: HiddenFindKind,
        targetReading: String = "",
        occurrenceCount: Int
    ) {
        self.articleID = articleID
        self.articleTitle = articleTitle
        self.text = text
        self.language = language
        self.target = target
        self.targetKind = targetKind
        self.targetReading = targetReading
        self.occurrenceCount = occurrenceCount
    }
}

public struct HiddenFindCell: Identifiable, Hashable, Sendable {
    public var id: Int
    public var text: String
    public var isTarget: Bool
    public var isWhitespace: Bool

    public init(id: Int, text: String, isTarget: Bool, isWhitespace: Bool = false) {
        self.id = id
        self.text = text
        self.isTarget = isTarget
        self.isWhitespace = isWhitespace
    }
}

public enum HiddenFindCells {
    public static func build(
        text: String,
        language: ContentLanguage,
        target: String
    ) -> [HiddenFindCell] {
        switch language {
        case .japanese:
            return japaneseCells(text: text, target: target)
        case .english:
            return englishCells(text: text, target: target)
        }
    }

    public static func normalizedWord(_ text: String) -> String {
        text
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.symbols))
            .lowercased()
    }

    private static func japaneseCells(text: String, target: String) -> [HiddenFindCell] {
        Array(text).enumerated().map { index, character in
            let piece = String(character)
            return HiddenFindCell(
                id: index,
                text: piece,
                isTarget: piece == target,
                isWhitespace: character.isWhitespace
            )
        }
    }

    private static func englishCells(text: String, target: String) -> [HiddenFindCell] {
        let wanted = normalizedWord(target)
        var cells: [HiddenFindCell] = []
        var buffer = ""

        func appendBuffer() {
            guard !buffer.isEmpty else { return }
            cells.append(
                HiddenFindCell(
                    id: cells.count,
                    text: buffer,
                    isTarget: normalizedWord(buffer) == wanted
                )
            )
            buffer = ""
        }

        for character in text {
            if character.isWhitespace {
                appendBuffer()
                cells.append(
                    HiddenFindCell(
                        id: cells.count,
                        text: String(character),
                        isTarget: false,
                        isWhitespace: true
                    )
                )
            } else {
                buffer.append(character)
            }
        }
        appendBuffer()
        return cells
    }
}

// MARK: - Session

public enum HiddenFindOutcome: Equatable, Sendable {
    case ignored
    case found(index: Int)
    case alreadyFound(index: Int)
    case wrong(index: Int)
}

public struct HiddenFindSession: Sendable {
    public let puzzle: HiddenFindPuzzle
    public let cells: [HiddenFindCell]
    public private(set) var found: Set<Int>
    public private(set) var wrong: Set<Int>

    public init(puzzle: HiddenFindPuzzle) {
        self.puzzle = puzzle
        self.cells = HiddenFindCells.build(
            text: puzzle.text,
            language: puzzle.language,
            target: puzzle.target
        )
        self.found = []
        self.wrong = []
    }

    public var targetCount: Int {
        cells.filter(\.isTarget).count
    }

    public var isComplete: Bool {
        targetCount > 0 && found.count >= targetCount
    }

    public var foundCount: Int { found.count }

    public mutating func tap(_ index: Int) -> HiddenFindOutcome {
        guard cells.indices.contains(index), !isComplete else { return .ignored }
        if found.contains(index) { return .alreadyFound(index: index) }
        guard cells[index].isTarget else {
            wrong.insert(index)
            return .wrong(index: index)
        }
        found.insert(index)
        wrong.remove(index)
        return .found(index: index)
    }

    public mutating func clearWrong() {
        wrong.removeAll()
    }
}
