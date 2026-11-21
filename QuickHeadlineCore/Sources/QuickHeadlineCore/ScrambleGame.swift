import Foundation

// MARK: - Sentence scramble

public struct ScrambleTile: Identifiable, Hashable, Sendable {
    public var id: Int
    public var text: String
    public var originalIndex: Int

    public init(id: Int, text: String, originalIndex: Int) {
        self.id = id
        self.text = text
        self.originalIndex = originalIndex
    }
}

/// One sentence taken apart. Tiles keep their original index so a round can
/// check the order without comparing duplicate words by text.
public struct ScrambleSession: Sendable {
    public let puzzle: SentencePuzzle
    public let tokens: [String]
    public private(set) var pool: [ScrambleTile]
    public private(set) var placed: [ScrambleTile]
    public private(set) var checked: Bool

    public init<R: RandomNumberGenerator>(puzzle: SentencePuzzle, using rng: inout R) {
        self.puzzle = puzzle
        self.tokens = puzzle.tokens
        var tiles = puzzle.tokens.enumerated().map { index, text in
            ScrambleTile(id: index, text: text, originalIndex: index)
        }
        tiles.shuffle(using: &rng)
        if tiles.count > 1, tiles.map(\.originalIndex) == Array(tiles.indices) {
            tiles = Array(tiles.dropFirst()) + [tiles[0]]
        }
        self.pool = tiles
        self.placed = []
        self.checked = false
    }

    public init(puzzle: SentencePuzzle) {
        var rng = SystemRandomNumberGenerator()
        self.init(puzzle: puzzle, using: &rng)
    }

    public var isComplete: Bool {
        placed.count == tokens.count
    }

    public var isCorrect: Bool {
        isComplete && placed.map(\.originalIndex) == Array(tokens.indices)
    }

    public var placedText: String {
        joined(placed.map(\.text))
    }

    public var originalText: String {
        joined(tokens)
    }

    public mutating func take(_ tileID: Int) {
        guard !checked, let index = pool.firstIndex(where: { $0.id == tileID }) else { return }
        placed.append(pool.remove(at: index))
    }

    public mutating func returnTile(_ tileID: Int) {
        guard let index = placed.firstIndex(where: { $0.id == tileID }) else { return }
        checked = false
        pool.append(placed.remove(at: index))
    }

    @discardableResult
    public mutating func check() -> Bool {
        guard isComplete else { return false }
        checked = true
        return isCorrect
    }

    public mutating func reshuffle<R: RandomNumberGenerator>(using rng: inout R) {
        pool.append(contentsOf: placed)
        placed = []
        checked = false
        pool.shuffle(using: &rng)
        if pool.count > 1, pool.map(\.originalIndex) == Array(pool.indices) {
            pool = Array(pool.dropFirst()) + [pool[0]]
        }
    }

    public mutating func reshuffle() {
        var rng = SystemRandomNumberGenerator()
        reshuffle(using: &rng)
    }

    private func joined(_ parts: [String]) -> String {
        switch puzzle.language {
        case .japanese:
            return parts.joined()
        case .english:
            return parts.joined(separator: " ")
        }
    }
}
