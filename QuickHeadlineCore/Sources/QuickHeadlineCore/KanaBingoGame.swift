import Foundation

// MARK: - Puzzle

/// A 5×5 listening bingo card. One line is chosen as the round's goal and its
/// five kana are called in a shuffled order; the other twenty cells are decoys.
/// The player hears a kana and taps where it is. No timer, no score.
public struct KanaBingoPuzzle: Hashable, Sendable {
    public static let columns = 5
    public static let rows = 5
    public static let lineLength = 5

    public var cells: [String]
    /// The five cell indices that make this round's bingo line.
    public var line: [Int]
    /// The line's indices in the order they are called.
    public var callOrder: [Int]
    /// Every row, column and diagonal, kept so the view can draw the card.
    public var lines: [[Int]]

    public init(cells: [String], line: [Int], callOrder: [Int], lines: [[Int]]) {
        self.cells = cells
        self.line = line
        self.callOrder = callOrder
        self.lines = lines
    }

    public var cellCount: Int { cells.count }
    public var columns: Int { Self.columns }
    public var rows: Int { Self.rows }
}

// MARK: - Generator

public enum KanaBingoGenerator {
    public static let minimumKana = KanaBingoPuzzle.columns * KanaBingoPuzzle.rows

    public static func make(kana: [String]) -> KanaBingoPuzzle? {
        var rng = SystemRandomNumberGenerator()
        return make(kana: kana, using: &rng)
    }

    public static func make<R: RandomNumberGenerator>(
        kana: [String],
        using rng: inout R
    ) -> KanaBingoPuzzle? {
        var seen = Set<String>()
        let unique = kana.filter {
            KanaSoundMap.isPlayable($0) && seen.insert($0).inserted
        }
        guard unique.count >= minimumKana else { return nil }

        let cells = Array(unique.shuffled(using: &rng).prefix(minimumKana))
        let lines = allLines()
        guard let line = lines.randomElement(using: &rng) else { return nil }
        let callOrder = line.shuffled(using: &rng)
        return KanaBingoPuzzle(cells: cells, line: line, callOrder: callOrder, lines: lines)
    }

    /// Rows, columns and the two diagonals of a square grid.
    public static func allLines(
        columns: Int = KanaBingoPuzzle.columns,
        rows: Int = KanaBingoPuzzle.rows
    ) -> [[Int]] {
        guard columns > 0, rows > 0 else { return [] }
        var lines: [[Int]] = []
        for row in 0..<rows {
            lines.append((0..<columns).map { row * columns + $0 })
        }
        for column in 0..<columns {
            lines.append((0..<rows).map { $0 * columns + column })
        }
        if columns == rows {
            lines.append((0..<rows).map { $0 * columns + $0 })
            lines.append((0..<rows).map { $0 * columns + (columns - 1 - $0) })
        }
        return lines
    }
}

// MARK: - Session

public enum KanaBingoOutcome: Equatable, Sendable {
    case ignored
    case wrong
    case marked
    case completed
}

public struct KanaBingoSession: Sendable {
    public let puzzle: KanaBingoPuzzle
    public private(set) var marked: Set<Int>
    /// How many of the line's kana have been found.
    public private(set) var called: Int

    public init(puzzle: KanaBingoPuzzle) {
        self.puzzle = puzzle
        self.marked = []
        self.called = 0
    }

    public var isComplete: Bool { called >= puzzle.callOrder.count }

    public var completedCount: Int { called }

    public var remainingCount: Int { max(0, puzzle.callOrder.count - called) }

    public var targetIndex: Int? {
        guard called < puzzle.callOrder.count else { return nil }
        return puzzle.callOrder[called]
    }

    public var targetKana: String? {
        guard let targetIndex, puzzle.cells.indices.contains(targetIndex) else { return nil }
        return puzzle.cells[targetIndex]
    }

    /// The kana is read twice so a single short sound is easier to catch. It is
    /// never shown before the player finds it.
    public var spokenText: String? {
        targetKana.map { "\($0)。\($0)。" }
    }

    public mutating func tap(_ index: Int) -> KanaBingoOutcome {
        guard !isComplete,
              let target = targetIndex,
              puzzle.cells.indices.contains(index)
        else { return .ignored }

        guard index == target else {
            return marked.contains(index) ? .ignored : .wrong
        }

        marked.insert(index)
        called += 1
        return isComplete ? .completed : .marked
    }
}
