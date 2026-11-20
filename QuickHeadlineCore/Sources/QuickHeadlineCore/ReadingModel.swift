import Foundation

public enum ReadingModel {
    /// Standard 46 hiragana in gojūon order.
    public static let hiragana: [String] = [
        "あ", "い", "う", "え", "お",
        "か", "き", "く", "け", "こ",
        "さ", "し", "す", "せ", "そ",
        "た", "ち", "つ", "て", "と",
        "な", "に", "ぬ", "ね", "の",
        "は", "ひ", "ふ", "へ", "ほ",
        "ま", "み", "む", "め", "も",
        "や", "ゆ", "よ",
        "ら", "り", "る", "れ", "ろ",
        "わ", "を", "ん"
    ]

    /// Rows for a 10-column gojūon table (vowels down, consonants across).
    public static let hiraganaRows: [[String?]] = [
        ["あ", "か", "さ", "た", "な", "は", "ま", "や", "ら", "わ"],
        ["い", "き", "し", "ち", "に", "ひ", "み", nil, "り", "を"],
        ["う", "く", "す", "つ", "ぬ", "ふ", "む", "ゆ", "る", "ん"],
        ["え", "け", "せ", "て", "ね", "へ", "め", nil, "れ", nil],
        ["お", "こ", "そ", "と", "の", "ほ", "も", "よ", "ろ", nil]
    ]

    public static let kanaGrid: [String?] = hiraganaRows.flatMap { $0 }

    public static func isJapaneseContentCharacter(_ ch: Character) -> Bool {
        guard let value = ch.unicodeScalars.first?.value else { return false }
        if value >= 0x3040 && value <= 0x30FF { return true }
        if value >= 0x3400 && value <= 0x4DBF { return true }
        if value >= 0x4E00 && value <= 0x9FFF { return true }
        if value == 0x3005 || value == 0x3006 || value == 0x30FC { return true }
        return false
    }

    public static func uniqueCharacters(in text: String) -> Set<String> {
        var set = Set<String>()
        for ch in text where isJapaneseContentCharacter(ch) {
            set.insert(String(ch))
        }
        return set
    }

    public static func percent(of characters: Set<String>, known: Set<String>) -> Double {
        guard !characters.isEmpty else { return 0 }
        let hit = characters.intersection(known).count
        return Double(hit) / Double(characters.count) * 100
    }

    public static func percent(article: Article, known: Set<String>) -> Double {
        percent(of: article.uniqueCharacters, known: known)
    }

    public static func overallPercent(articles: [Article], known: Set<String>) -> Double {
        var all = Set<String>()
        for article in articles {
            all.formUnion(article.uniqueCharacters)
        }
        return percent(of: all, known: known)
    }

    public static func seededHiragana(level: Int) -> [String] {
        switch level {
        case 0: return []
        case 1: return Array(hiragana.prefix(18))
        case 2: return hiragana
        default: return Array(hiragana.prefix(18))
        }
    }
}
