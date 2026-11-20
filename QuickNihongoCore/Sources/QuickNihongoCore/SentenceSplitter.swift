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

    /// Splits a note body into readable sentences and derives readings.
    public static func sentences(from body: String, limit: Int = 24) -> [Sentence] {
        let text = normalize(body)
        var raw: [String] = []

        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let piece = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !piece.isEmpty { raw.append(piece) }
            return true
        }

        if raw.count <= 1 {
            raw = fallbackSplit(text)
        }

        var seen = Set<String>()
        var result: [Sentence] = []
        for piece in raw {
            let cleaned = clean(piece)
            guard cleaned.count >= 4, containsJapanese(cleaned), !seen.contains(cleaned) else { continue }
            seen.insert(cleaned)
            let tokens = FuriganaEngine.tokenize(cleaned)
            let reading = tokens.map { $0.reading.isEmpty ? $0.surface : $0.reading }.joined()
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

    private static func clean(_ text: String) -> String {
        var s = text
        s = s.replacingOccurrences(of: "https?://\\S+", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "[#＃][^\\s#＃]+", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        s = s.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "・-—–")))
        // Drop lines that are only emoji / symbols even if they contain a stray kana.
        let letters = s.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || $0.value >= 0x3040 }
        if letters.count < 3 { return "" }
        return s
    }

    private static func fallbackSplit(_ text: String) -> [String] {
        var pieces: [String] = []
        var current = ""
        for ch in text {
            current.append(ch)
            if ch == "。" || ch == "！" || ch == "？" || ch == "\n" {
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
