import Foundation

// MARK: - Sound units

/// Shiritori reads the last sound of one word and looks for a word that starts
/// with it. Japanese uses the reading, not the written kanji.
public enum WordChainSound {
    private static let smallKana: [Character: Character] = [
        "ゃ": "や", "ゅ": "ゆ", "ょ": "よ",
        "ぁ": "あ", "ぃ": "い", "ぅ": "う", "ぇ": "え", "ぉ": "お",
        "っ": "つ", "ゎ": "わ"
    ]

    private static let vowelKana: [Character: Character] = [
        "a": "あ", "i": "い", "u": "う", "e": "え", "o": "お"
    ]

    private static let kanaVowels: [Character: Character] = {
        var map: [Character: Character] = [:]
        for character in "あかがさざただなはばぱまやらわ" { map[character] = "a" }
        for character in "いきぎしじちぢにひびぴみり" { map[character] = "i" }
        for character in "うくぐすずつづぬふぶぷむゆる" { map[character] = "u" }
        for character in "えけげせぜてでねへべぺめれ" { map[character] = "e" }
        for character in "おこごそぞとどのほぼぽもよろを" { map[character] = "o" }
        return map
    }()

    public static func firstUnit(of pair: WordPair) -> String? {
        switch pair.language {
        case .japanese:
            guard let kana = kanaText(of: pair), let first = kana.first else { return nil }
            return String(smallKana[first] ?? first)
        case .english:
            guard let first = letters(of: pair.word).first else { return nil }
            return String(first)
        }
    }

    public static func lastUnit(of pair: WordPair) -> String? {
        switch pair.language {
        case .japanese:
            guard let kana = kanaText(of: pair), let last = kana.last else { return nil }
            if last == "ー" {
                guard kana.count >= 2 else { return nil }
                let previous = Array(kana)[kana.count - 2]
                guard let vowel = kanaVowels[previous] else { return nil }
                return vowelKana[vowel].map(String.init)
            }
            return String(smallKana[last] ?? last)
        case .english:
            guard let last = letters(of: pair.word).last else { return nil }
            return String(last)
        }
    }

    public static func isTerminal(_ unit: String, language: ContentLanguage) -> Bool {
        language == .japanese && unit == "ん"
    }

    private static func kanaText(of pair: WordPair) -> [Character]? {
        let source = pair.reading.isEmpty ? pair.word : pair.reading
        let hiragana = KanaHangul.katakanaToHiragana(source)
        let kana = Array(hiragana).filter { character in
            guard let value = character.unicodeScalars.first?.value else { return false }
            return (0x3041...0x3096).contains(value) || character == "ー"
        }
        return kana.isEmpty ? nil : kana
    }

    private static func letters(of text: String) -> [Character] {
        Array(text.lowercased()).filter { $0.isLetter }
    }
}

// MARK: - Session

public enum WordChainOutcome: Equatable, Sendable {
    case ignored
    case linked(wordID: String)
    case finished(wordID: String)
    case wrong(wordID: String)
}

public struct WordChainSession: Sendable {
    public let language: ContentLanguage
    public let words: [WordPair]
    public private(set) var chain: [WordPair]
    public private(set) var remaining: [WordPair]
    public private(set) var lastUnit: String?
    public private(set) var finished: Bool

    public init<R: RandomNumberGenerator>(
        words: [WordPair],
        limit: Int = 8,
        startID: String? = nil,
        using rng: inout R
    ) {
        let valid = words.filter {
            WordChainSound.firstUnit(of: $0) != nil && WordChainSound.lastUnit(of: $0) != nil
        }
        let language = words.first?.language ?? .japanese
        let limit = max(2, limit)

        var start: WordPair?
        var chosen: [WordPair] = []

        if let startID, let explicit = valid.first(where: { $0.id == startID }) {
            start = explicit
            let rest = valid.filter { $0.id != explicit.id }.shuffled(using: &rng)
            chosen = [explicit] + rest.prefix(limit - 1)
        } else {
            for _ in 0..<80 where start == nil {
                let subset = Array(valid.shuffled(using: &rng).prefix(limit))
                for candidate in subset.shuffled(using: &rng) {
                    guard let last = WordChainSound.lastUnit(of: candidate),
                          !WordChainSound.isTerminal(last, language: language) else { continue }
                    let hasNext = subset.contains {
                        $0.id != candidate.id && WordChainSound.firstUnit(of: $0) == last
                    }
                    if hasNext {
                        start = candidate
                        chosen = subset
                        break
                    }
                }
            }
            if start == nil {
                for candidate in valid.shuffled(using: &rng) {
                    guard let last = WordChainSound.lastUnit(of: candidate),
                          !WordChainSound.isTerminal(last, language: language) else { continue }
                    let others = valid.filter { $0.id != candidate.id }
                    guard let next = others.first(where: { WordChainSound.firstUnit(of: $0) == last }) else {
                        continue
                    }
                    start = candidate
                    let rest = others.filter { $0.id != next.id }.shuffled(using: &rng)
                    chosen = [candidate, next] + rest.prefix(max(0, limit - 2))
                    break
                }
            }
            if start == nil {
                start = valid.first
                chosen = Array(valid.prefix(limit))
            }
        }

        let firstUnit = start.flatMap { WordChainSound.lastUnit(of: $0) }
        let rest = chosen.filter { $0.id != start?.id }.shuffled(using: &rng)
        let noContinuation = firstUnit.map { unit in
            WordChainSound.isTerminal(unit, language: language)
                || !rest.contains { WordChainSound.firstUnit(of: $0) == unit }
        } ?? true

        self.language = language
        self.words = chosen
        self.chain = start.map { [$0] } ?? []
        self.remaining = rest
        self.lastUnit = firstUnit
        self.finished = start == nil || noContinuation
    }

    public init(words: [WordPair], limit: Int = 8, startID: String? = nil) {
        var rng = SystemRandomNumberGenerator()
        self.init(words: words, limit: limit, startID: startID, using: &rng)
    }

    public var isComplete: Bool { finished }

    public var requiredUnit: String? {
        finished ? nil : lastUnit
    }

    public var chainText: String {
        chain.map(\.word).joined(separator: " → ")
    }

    public mutating func choose(_ wordID: String) -> WordChainOutcome {
        guard !finished, let required = lastUnit else { return .ignored }
        guard let index = remaining.firstIndex(where: { $0.id == wordID }) else { return .ignored }
        let word = remaining[index]
        guard WordChainSound.firstUnit(of: word) == required else {
            return .wrong(wordID: wordID)
        }

        remaining.remove(at: index)
        chain.append(word)
        lastUnit = WordChainSound.lastUnit(of: word)

        let terminal = lastUnit.map {
            WordChainSound.isTerminal($0, language: language)
        } ?? true
        let canContinue = lastUnit.map { unit in
            remaining.contains { WordChainSound.firstUnit(of: $0) == unit }
        } ?? false

        if terminal || !canContinue {
            finished = true
            return .finished(wordID: wordID)
        }
        return .linked(wordID: wordID)
    }

    /// Whether a pool can produce a chain of at least `minimumLength` words.
    /// Used to keep the game card locked until it is actually playable.
    public static func hasChain(words: [WordPair], minimumLength: Int = 3) -> Bool {
        let valid = words.filter {
            WordChainSound.firstUnit(of: $0) != nil && WordChainSound.lastUnit(of: $0) != nil
        }
        guard valid.count >= minimumLength else { return false }
        let language = valid.first?.language ?? .japanese

        func search(_ current: WordPair, used: Set<String>, depth: Int) -> Bool {
            if depth >= minimumLength { return true }
            guard let last = WordChainSound.lastUnit(of: current),
                  !WordChainSound.isTerminal(last, language: language) else { return false }
            for next in valid where !used.contains(next.id) {
                guard WordChainSound.firstUnit(of: next) == last else { continue }
                if search(next, used: used.union([next.id]), depth: depth + 1) {
                    return true
                }
            }
            return false
        }

        for start in valid {
            if search(start, used: [start.id], depth: 1) { return true }
        }
        return false
    }
}
