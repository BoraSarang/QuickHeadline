import Foundation
import NaturalLanguage

public enum SentenceSplitter {
    private static let japanese: CharacterSet = {
        var set = CharacterSet()
        set.insert(charactersIn: UnicodeScalar(0x3040)!...UnicodeScalar(0x30FF)!)
        set.insert(charactersIn: UnicodeScalar(0x3400)!...UnicodeScalar(0x4DBF)!)
        set.insert(charactersIn: UnicodeScalar(0x4E00)!...UnicodeScalar(0x9FFF)!)
        set.insert(charactersIn: UnicodeScalar(0x3005)!...UnicodeScalar(0x3006)!)
        set.insert(UnicodeScalar(0x30FC)!)
        return set
    }()

    public static func containsJapanese(_ text: String) -> Bool {
        text.rangeOfCharacter(from: japanese) != nil
    }

    /// Splits a body into readable sentences and derives readings.
    public static func sentences(from body: String, language: ContentLanguage = .japanese, limit: Int = 24) -> [Sentence] {
        let text = normalize(body)
        var raw: [String] = []

        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        tokenizer.setLanguage(language == .japanese ? .japanese : .english)
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let piece = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !piece.isEmpty { raw.append(piece) }
            return true
        }

        if raw.count <= 1 {
            raw = fallbackSplit(text, language: language)
        }

        var seen = Set<String>()
        var result: [Sentence] = []
        for piece in raw {
            let cleaned = clean(piece, language: language)
            let minimum = language == .japanese ? 4 : 20
            guard cleaned.count >= minimum,
                  language == .english || containsJapanese(cleaned),
                  !seen.contains(cleaned) else { continue }
            seen.insert(cleaned)
            let tokens = FuriganaEngine.tokenize(cleaned, language: language)
            let reading = language.usesFurigana
                ? tokens.map { $0.reading.isEmpty ? $0.surface : $0.reading }.joined()
                : ""
            result.append(Sentence(
                index: result.count,
                text: cleaned,
                reading: reading,
                meaning: "",
                tokens: tokens
            ))
            if result.count >= limit { break }
        }
        return result
    }

    public static func normalize(_ text: String) -> String {
        var s = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{3000}", with: " ")
        s = s.replacingOccurrences(of: "[ \t]+", with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func clean(_ text: String, language: ContentLanguage) -> String {
        var s = text
        s = s.replacingOccurrences(of: "https?://\\S+", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "[#＃][^\\s#＃]+", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        s = s.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "・-—–")))
        switch language {
        case .japanese:
            // Drop lines that are only emoji / symbols even if they contain a stray kana.
            let letters = s.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || $0.value >= 0x3040 }
            if letters.count < 3 { return "" }
        case .english:
            let letters = s.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
            if letters.count < 12 { return "" }
            // 영어 사이트의 탐색·구독 안내 문장을 걷어낸다.
            let lowered = s.lowercased()
            let noise = ["sign up", "subscribe", "newsletter", "advertisement", "share this",
                         "related content", "read more", "follow us", "download the app",
                         "this article is more than", "get our morning"]
            if noise.contains(where: { lowered.hasPrefix($0) || (lowered.count < 90 && lowered.contains($0)) }) {
                return ""
            }
        }
        return s
    }

    private static func fallbackSplit(_ text: String, language: ContentLanguage) -> [String] {
        var pieces: [String] = []
        var current = ""
        let terminators: Set<Character> = language == .japanese
            ? ["。", "！", "？"]
            : [".", "!", "?"]
        for ch in text {
            current.append(ch)
            if terminators.contains(ch) || ch == "\n" {
                let t = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { pieces.append(t) }
                current = ""
            }
        }
        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { pieces.append(tail) }
        return pieces
    }
}
