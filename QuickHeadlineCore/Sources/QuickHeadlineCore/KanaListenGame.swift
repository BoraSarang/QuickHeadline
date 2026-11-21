import Foundation

// MARK: - Puzzle

/// One listening round: the app reads a kana aloud, the player picks which
/// character it was. Choices are distinct sounds, so two kana that a Japanese
/// voice would pronounce the same never appear together.
public struct KanaListenPuzzle: Identifiable, Hashable, Sendable {
    public var id: String { target + "|" + choices.joined() }
    public var target: String
    public var choices: [String]
    public var reading: String
    public var sourceTitle: String?

    public init(
        target: String,
        choices: [String],
        reading: String,
        sourceTitle: String? = nil
    ) {
        self.target = target
        self.choices = choices
        self.reading = reading
        self.sourceTitle = sourceTitle
    }

    /// The exact text handed to the speech engine. The kana is read twice so a
    /// single short sound is easier to catch; it is never shown before solving.
    public var spokenText: String {
        "\(target)。\(target)。"
    }
}

// MARK: - Generator

public enum KanaListenGenerator {
    public static let choiceCount = 6
    public static let minimumKana = choiceCount

    public static func make(pairs: [KanaPair]) -> KanaListenPuzzle? {
        var rng = SystemRandomNumberGenerator()
        return make(pairs: pairs, using: &rng)
    }

    public static func make<R: RandomNumberGenerator>(
        pairs: [KanaPair],
        using rng: inout R
    ) -> KanaListenPuzzle? {
        var seenReadings = Set<String>()
        var pool: [KanaPair] = []
        for pair in pairs {
            guard KanaSoundMap.isPlayable(pair.character) else { continue }
            let reading = MiniDictionary.kanaLabel(pair.character)
            guard !reading.isEmpty, seenReadings.insert(reading).inserted else { continue }
            pool.append(pair)
        }
        guard pool.count >= minimumKana else { return nil }

        guard let target = pool.randomElement(using: &rng) else { return nil }
        let distractors = pool
            .filter { $0.id != target.id }
            .shuffled(using: &rng)
            .prefix(choiceCount - 1)

        let choices = ([target] + distractors)
            .map(\.character)
            .shuffled(using: &rng)

        return KanaListenPuzzle(
            target: target.character,
            choices: choices,
            reading: MiniDictionary.kanaLabel(target.character),
            sourceTitle: target.sourceTitle
        )
    }
}

// MARK: - Session

public enum KanaListenOutcome: Equatable, Sendable {
    case ignored
    case correct(choice: String)
    case wrong(choice: String)
}

public struct KanaListenSession: Sendable {
    public let puzzle: KanaListenPuzzle
    public private(set) var solved: Bool
    public private(set) var wrong: Set<String>

    public init(puzzle: KanaListenPuzzle) {
        self.puzzle = puzzle
        self.solved = false
        self.wrong = []
    }

    public var isComplete: Bool { solved }

    public var remainingChoices: [String] {
        puzzle.choices.filter { !wrong.contains($0) }
    }

    public mutating func tap(_ choice: String) -> KanaListenOutcome {
        guard puzzle.choices.contains(choice), !solved else { return .ignored }
        if choice == puzzle.target {
            solved = true
            wrong.removeAll()
            return .correct(choice: choice)
        }
        wrong.insert(choice)
        return .wrong(choice: choice)
    }

    public mutating func clearWrong() {
        wrong.removeAll()
    }
}
