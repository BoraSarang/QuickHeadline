import Foundation

// MARK: - Kana sounds

/// The vowel and consonant a kana belongs to. Two kana link when they share a
/// vowel (か・さ) or a consonant (か・き). This is the whole rule of the path
/// game, so it lives in the core and stays independent of the UI.
public struct KanaSound: Hashable, Sendable {
    public var vowel: Character?
    public var consonant: Character?

    public init(vowel: Character?, consonant: Character?) {
        self.vowel = vowel
        self.consonant = consonant
    }

    public func links(to other: KanaSound) -> Bool {
        if let vowel, let otherVowel = other.vowel, vowel == otherVowel {
            return true
        }
        if let consonant, let otherConsonant = other.consonant, consonant == otherConsonant {
            return true
        }
        return false
    }
}

public enum KanaSoundMap {
    private static let rows: [(String, Character?)] = [
        ("あいうえお", nil),
        ("かきくけこ", "k"),
        ("がぎぐげご", "g"),
        ("さしすせそ", "s"),
        ("ざじずぜぞ", "z"),
        ("たちつてと", "t"),
        ("だぢづでど", "d"),
        ("なにぬねの", "n"),
        ("はひふへほ", "h"),
        ("ばびぶべぼ", "b"),
        ("ぱぴぷぺぽ", "p"),
        ("まみむめも", "m"),
        ("やゆよ", "y"),
        ("らりるれろ", "r"),
        ("わを", "w")
    ]

    private static let vowels: [Character: Character] = {
        var map: [Character: Character] = [:]
        for character in "あかがさざただなはばぱまやらわ" { map[character] = "a" }
        for character in "いきぎしじちぢにひびぴみり" { map[character] = "i" }
        for character in "うくぐすずつづぬふぶぷむゆる" { map[character] = "u" }
        for character in "えけげせぜてでねへべぺめれ" { map[character] = "e" }
        for character in "おこごそぞとどのほぼぽもよろを" { map[character] = "o" }
        return map
    }()

    private static let table: [Character: KanaSound] = {
        var map: [Character: KanaSound] = [:]
        for (row, consonant) in rows {
            for character in row {
                map[character] = KanaSound(vowel: vowels[character], consonant: consonant)
            }
        }
        return map
    }()

    /// `nil` for ん, っ and small kana — they have no sound family to link by.
    public static func sound(of character: String) -> KanaSound? {
        guard character.count == 1, let first = character.first else { return nil }
        let hiragana = KanaHangul.katakanaToHiragana(String(first))
        guard let base = hiragana.first else { return nil }
        return table[base]
    }

    public static func isPlayable(_ character: String) -> Bool {
        sound(of: character) != nil
    }
}

// MARK: - Puzzle

public struct KanaPathTile: Identifiable, Hashable, Sendable {
    public var id: Int
    public var character: String
    public var sound: KanaSound

    public init(id: Int, character: String, sound: KanaSound) {
        self.id = id
        self.character = character
        self.sound = sound
    }
}

public struct KanaPathPuzzle: Sendable {
    public var columns: Int
    public var rows: Int
    public var tiles: [KanaPathTile]
    public var startIndex: Int
    public var goalIndex: Int
    /// One valid walk, kept for tests and for the "새 길" seed.
    public var solution: [Int]

    public init(
        columns: Int,
        rows: Int,
        tiles: [KanaPathTile],
        startIndex: Int,
        goalIndex: Int,
        solution: [Int]
    ) {
        self.columns = columns
        self.rows = rows
        self.tiles = tiles
        self.startIndex = startIndex
        self.goalIndex = goalIndex
        self.solution = solution
    }

    public var cellCount: Int { columns * rows }

    public func tile(at index: Int) -> KanaPathTile? {
        tiles.indices.contains(index) ? tiles[index] : nil
    }

    public func neighbors(of index: Int) -> [Int] {
        guard columns > 0, rows > 0, index >= 0, index < cellCount else { return [] }
        let column = index % columns
        let row = index / columns
        var result: [Int] = []
        if column > 0 { result.append(index - 1) }
        if column + 1 < columns { result.append(index + 1) }
        if row > 0 { result.append(index - columns) }
        if row + 1 < rows { result.append(index + columns) }
        return result
    }

    public func canLink(_ first: Int, _ second: Int) -> Bool {
        guard let a = tile(at: first), let b = tile(at: second) else { return false }
        return a.sound.links(to: b.sound)
    }
}

// MARK: - Generator

public enum KanaPathGenerator {
    public static let defaultColumns = 5
    public static let defaultRows = 4
    public static let defaultPathLength = 5
    public static let minimumKana = 8

    public static func make(
        kana: [String],
        columns: Int = defaultColumns,
        rows: Int = defaultRows,
        pathLength: Int = defaultPathLength
    ) -> KanaPathPuzzle? {
        var rng = SystemRandomNumberGenerator()
        return make(
            kana: kana,
            columns: columns,
            rows: rows,
            pathLength: pathLength,
            using: &rng
        )
    }

    public static func make<R: RandomNumberGenerator>(
        kana: [String],
        columns: Int = defaultColumns,
        rows: Int = defaultRows,
        pathLength: Int = defaultPathLength,
        using rng: inout R
    ) -> KanaPathPuzzle? {
        let cellCount = columns * rows
        guard columns >= 2, rows >= 2, cellCount >= pathLength, pathLength >= 2 else { return nil }

        var seen = Set<String>()
        var pool: [(character: String, sound: KanaSound)] = []
        for character in kana {
            guard seen.insert(character).inserted,
                  let sound = KanaSoundMap.sound(of: character) else { continue }
            pool.append((character, sound))
        }
        guard pool.count >= max(minimumKana, pathLength) else { return nil }

        guard let chain = makeChain(from: pool, length: pathLength, using: &rng),
              let walk = makeWalk(columns: columns, rows: rows, length: pathLength, using: &rng) else {
            return nil
        }

        var characters = [String](repeating: "", count: cellCount)
        for (offset, index) in walk.enumerated() {
            characters[index] = chain[offset].character
        }
        let used = Set(chain.map(\.character))
        let leftovers = pool.filter { !used.contains($0.character) }
        let fillers = leftovers.isEmpty ? pool : leftovers
        for index in 0..<cellCount where characters[index].isEmpty {
            characters[index] = fillers.randomElement(using: &rng)!.character
        }

        let tiles = characters.enumerated().map { index, character in
            KanaPathTile(
                id: index,
                character: character,
                sound: KanaSoundMap.sound(of: character)
                    ?? KanaSound(vowel: nil, consonant: nil)
            )
        }
        return KanaPathPuzzle(
            columns: columns,
            rows: rows,
            tiles: tiles,
            startIndex: walk[0],
            goalIndex: walk[walk.count - 1],
            solution: walk
        )
    }

    private static func makeChain<R: RandomNumberGenerator>(
        from pool: [(character: String, sound: KanaSound)],
        length: Int,
        using rng: inout R
    ) -> [(character: String, sound: KanaSound)]? {
        let shuffled = pool.shuffled(using: &rng)
        var path: [(character: String, sound: KanaSound)] = []
        var used = Set<String>()
        var visits = 0

        func search(_ last: KanaSound?) -> Bool {
            if path.count == length { return true }
            visits += 1
            guard visits < 20_000 else { return false }
            for candidate in shuffled where !used.contains(candidate.character) {
                guard last == nil || last!.links(to: candidate.sound) else { continue }
                used.insert(candidate.character)
                path.append(candidate)
                if search(candidate.sound) { return true }
                path.removeLast()
                used.remove(candidate.character)
            }
            return false
        }

        return search(nil) ? path : nil
    }

    private static func makeWalk<R: RandomNumberGenerator>(
        columns: Int,
        rows: Int,
        length: Int,
        using rng: inout R
    ) -> [Int]? {
        let cellCount = columns * rows
        for _ in 0..<240 {
            var walk: [Int] = []
            var used = Set<Int>()
            var current = Int.random(in: 0..<cellCount, using: &rng)
            walk.append(current)
            used.insert(current)
            while walk.count < length {
                let column = current % columns
                let row = current / columns
                var options: [Int] = []
                if column > 0 { options.append(current - 1) }
                if column + 1 < columns { options.append(current + 1) }
                if row > 0 { options.append(current - columns) }
                if row + 1 < rows { options.append(current + columns) }
                let open = options.filter { !used.contains($0) }
                guard let next = open.randomElement(using: &rng) else { break }
                walk.append(next)
                used.insert(next)
                current = next
            }
            if walk.count == length { return walk }
        }
        return nil
    }
}

// MARK: - Session

public enum KanaPathOutcome: Equatable, Sendable {
    case ignored
    case started
    case stepped(index: Int)
    case completed(index: Int)
    case undone(index: Int?)
    case notStart(index: Int)
    case notAdjacent(index: Int)
    case noLink(index: Int)
}

public struct KanaPathSession: Sendable {
    public let puzzle: KanaPathPuzzle
    public private(set) var path: [Int]
    public private(set) var completed: Bool

    public init(puzzle: KanaPathPuzzle) {
        self.puzzle = puzzle
        self.path = []
        self.completed = false
    }

    public var isComplete: Bool { completed }

    public var currentIndex: Int? { path.last }

    /// Tiles that would extend the path right now. When the path is empty the
    /// start tile is the only sensible next tap.
    public var validNextIndices: [Int] {
        guard !completed else { return [] }
        guard let last = path.last else { return [puzzle.startIndex] }
        return puzzle.neighbors(of: last).filter { index in
            !path.contains(index) && puzzle.canLink(last, index)
        }
    }

    public var pathText: String {
        path.compactMap { puzzle.tile(at: $0)?.character }.joined(separator: " → ")
    }

    public mutating func tap(_ index: Int) -> KanaPathOutcome {
        guard puzzle.tiles.indices.contains(index), !completed else { return .ignored }

        if path.isEmpty {
            guard index == puzzle.startIndex else { return .notStart(index: index) }
            path = [index]
            return .started
        }

        if let existing = path.firstIndex(of: index) {
            if existing == 0, path.count == 1 {
                path = []
                return .undone(index: nil)
            }
            path.removeSubrange((existing + 1)...)
            return .undone(index: existing == 0 ? nil : index)
        }

        guard let last = path.last else { return .ignored }
        guard puzzle.neighbors(of: last).contains(index) else {
            return .notAdjacent(index: index)
        }
        guard puzzle.canLink(last, index) else {
            return .noLink(index: index)
        }

        path.append(index)
        if index == puzzle.goalIndex {
            completed = true
            return .completed(index: index)
        }
        return .stepped(index: index)
    }
}
