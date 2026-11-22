import Foundation

// MARK: - Pair

/// One memory pair: a face and its answer. The same shape covers kana ↔ reading
/// and word ↔ meaning, so a curated theme can hand its own words to the board.
public struct MemoryPair: Identifiable, Hashable, Sendable {
    public var id: String { term + "\u{1F}" + answer }
    public var term: String
    public var answer: String
    public var hint: String?

    public init(term: String, answer: String, hint: String? = nil) {
        self.term = term
        self.answer = answer
        self.hint = hint
    }
}

// MARK: - Card

public struct MemoryCard: Identifiable, Hashable, Sendable {
    public var id: String { pairID + "|" + (isAnswer ? "a" : "t") }
    public var pairID: String
    public var text: String
    public var hint: String?
    public var isAnswer: Bool

    public init(pairID: String, text: String, hint: String?, isAnswer: Bool) {
        self.pairID = pairID
        self.text = text
        self.hint = hint
        self.isAnswer = isAnswer
    }
}

// MARK: - Session

public enum MemoryOutcome: Equatable, Sendable {
    case ignored
    /// The first card of a pair is face up; nothing to compare yet.
    case first
    case match
    /// Two different pairs are face up. The view keeps them visible for a
    /// moment, then calls `hideMismatch()`.
    case miss
}

public struct MemorySession: Sendable {
    public let pairCount: Int
    public private(set) var cards: [MemoryCard]
    /// Indices of cards currently face up, in the order they were turned.
    public private(set) var faceUp: [Int]
    public private(set) var matched: Set<String>
    public private(set) var moves: Int

    public init?<R: RandomNumberGenerator>(
        pairs: [MemoryPair],
        using rng: inout R
    ) {
        var seen = Set<String>()
        let unique = pairs.filter {
            !$0.term.isEmpty && !$0.answer.isEmpty && seen.insert($0.id).inserted
        }
        guard unique.count >= MemoryGenerator.minimumPairs else { return nil }

        var built: [MemoryCard] = []
        built.reserveCapacity(unique.count * 2)
        for pair in unique {
            built.append(
                MemoryCard(pairID: pair.id, text: pair.term, hint: pair.hint, isAnswer: false)
            )
            built.append(
                MemoryCard(pairID: pair.id, text: pair.answer, hint: pair.hint, isAnswer: true)
            )
        }
        built.shuffle(using: &rng)

        pairCount = unique.count
        cards = built
        faceUp = []
        matched = []
        moves = 0
    }

    public init?(pairs: [MemoryPair]) {
        var rng = SystemRandomNumberGenerator()
        self.init(pairs: pairs, using: &rng)
    }

    public var isComplete: Bool { matched.count == pairCount }

    public var matchedCount: Int { matched.count }

    public func isFaceUp(_ index: Int) -> Bool {
        faceUp.contains(index)
    }

    public func isMatched(_ card: MemoryCard) -> Bool {
        matched.contains(card.pairID)
    }

    /// Turn a card over. A third tap while two cards are open is ignored, as is
    /// tapping a card that is already face up or matched.
    public mutating func flip(_ index: Int) -> MemoryOutcome {
        guard cards.indices.contains(index) else { return .ignored }
        let card = cards[index]
        guard !matched.contains(card.pairID),
              !faceUp.contains(index),
              faceUp.count < 2
        else { return .ignored }

        faceUp.append(index)
        guard faceUp.count == 2 else { return .first }

        moves += 1
        let first = cards[faceUp[0]]
        if first.pairID == card.pairID {
            matched.insert(card.pairID)
            faceUp.removeAll()
            return .match
        }
        return .miss
    }

    public mutating func hideMismatch() {
        guard faceUp.count == 2 else { return }
        faceUp.removeAll()
    }
}

// MARK: - Generator

public enum MemoryGenerator {
    public static let pairLimit = 6
    public static let minimumPairs = 3

    public static func make(
        pairs: [MemoryPair],
        limit: Int = pairLimit
    ) -> MemorySession? {
        var rng = SystemRandomNumberGenerator()
        return make(pairs: pairs, limit: limit, using: &rng)
    }

    public static func make<R: RandomNumberGenerator>(
        pairs: [MemoryPair],
        limit: Int = pairLimit,
        using rng: inout R
    ) -> MemorySession? {
        var seen = Set<String>()
        let unique = pairs.filter {
            !$0.term.isEmpty && !$0.answer.isEmpty && seen.insert($0.id).inserted
        }
        guard unique.count >= minimumPairs else { return nil }
        let wanted = max(minimumPairs, min(limit, unique.count))
        let chosen = Array(unique.shuffled(using: &rng).prefix(wanted))
        return MemorySession(pairs: chosen, using: &rng)
    }
}
