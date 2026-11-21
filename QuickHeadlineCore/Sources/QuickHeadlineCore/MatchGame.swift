import Foundation

// MARK: - Match game

public struct MatchPair: Identifiable, Hashable, Sendable {
    public var id: String
    public var term: String
    public var answer: String
    public var hint: String?

    public init(id: String, term: String, answer: String, hint: String? = nil) {
        self.id = id
        self.term = term
        self.answer = answer
        self.hint = hint
    }
}

public struct MatchCard: Identifiable, Hashable, Sendable {
    public enum Face: String, Hashable, Sendable {
        case term
        case answer
    }

    public var id: String { pairID + "|" + face.rawValue }
    public var pairID: String
    public var text: String
    public var face: Face
    public var hint: String?

    public init(pairID: String, text: String, face: Face, hint: String? = nil) {
        self.pairID = pairID
        self.text = text
        self.face = face
        self.hint = hint
    }
}

public enum MatchOutcome: Equatable, Sendable {
    case ignored
    case selected
    case deselected
    case matched(pairID: String)
    case mismatch(firstID: String, secondID: String)
}

/// A single round of the pair-matching game. The board is dealt once; every
/// tap either selects, deselects, completes a pair or counts a mismatch.
public struct MatchSession: Sendable {
    public let pairs: [MatchPair]
    public private(set) var cards: [MatchCard]
    public private(set) var matchedPairIDs: Set<String>
    public private(set) var selectedCardID: String?
    public private(set) var mistakes: Int

    public init<R: RandomNumberGenerator>(pairs: [MatchPair], limit: Int = 6, using rng: inout R) {
        let chosen = Array(pairs.shuffled(using: &rng).prefix(max(0, limit)))
        self.pairs = chosen
        var dealt: [MatchCard] = []
        for pair in chosen {
            dealt.append(MatchCard(pairID: pair.id, text: pair.term, face: .term, hint: pair.hint))
            dealt.append(MatchCard(pairID: pair.id, text: pair.answer, face: .answer, hint: pair.hint))
        }
        self.cards = dealt.shuffled(using: &rng)
        self.matchedPairIDs = []
        self.selectedCardID = nil
        self.mistakes = 0
    }

    public init(pairs: [MatchPair], limit: Int = 6) {
        var rng = SystemRandomNumberGenerator()
        self.init(pairs: pairs, limit: limit, using: &rng)
    }

    public var isComplete: Bool {
        !pairs.isEmpty && matchedPairIDs.count == pairs.count
    }

    public func isMatched(_ card: MatchCard) -> Bool {
        matchedPairIDs.contains(card.pairID)
    }

    public mutating func choose(_ cardID: String) -> MatchOutcome {
        guard let card = cards.first(where: { $0.id == cardID }),
              !matchedPairIDs.contains(card.pairID) else {
            return .ignored
        }

        guard let selectedCardID,
              let first = cards.first(where: { $0.id == selectedCardID }) else {
            self.selectedCardID = cardID
            return .selected
        }

        if first.id == card.id {
            self.selectedCardID = nil
            return .deselected
        }

        if first.pairID == card.pairID {
            matchedPairIDs.insert(card.pairID)
            self.selectedCardID = nil
            return .matched(pairID: card.pairID)
        }

        mistakes += 1
        self.selectedCardID = nil
        return .mismatch(firstID: first.id, secondID: card.id)
    }
}
