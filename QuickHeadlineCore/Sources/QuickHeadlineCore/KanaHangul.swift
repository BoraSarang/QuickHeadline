import Foundation

/// Deterministic kana → Korean transcription.
/// Kanji are never guessed here: callers pass the hiragana reading produced by
/// `FuriganaEngine` (or a curated sample reading).
public enum KanaHangul {
    private static let syllables: [Character: String] = [
        "あ": "아", "い": "이", "う": "우", "え": "에", "お": "오",
        "か": "카", "き": "키", "く": "쿠", "け": "케", "こ": "코",
        "が": "가", "ぎ": "기", "ぐ": "구", "げ": "게", "ご": "고",
        "さ": "사", "し": "시", "す": "스", "せ": "세", "そ": "소",
        "ざ": "자", "じ": "지", "ず": "즈", "ぜ": "제", "ぞ": "조",
        "た": "타", "ち": "치", "つ": "츠", "て": "테", "と": "토",
        "だ": "다", "ぢ": "지", "づ": "즈", "で": "데", "ど": "도",
        "な": "나", "に": "니", "ぬ": "누", "ね": "네", "の": "노",
        "は": "하", "ひ": "히", "ふ": "후", "へ": "헤", "ほ": "호",
        "ば": "바", "び": "비", "ぶ": "부", "べ": "베", "ぼ": "보",
        "ぱ": "파", "ぴ": "피", "ぷ": "푸", "ぺ": "페", "ぽ": "포",
        "ま": "마", "み": "미", "む": "무", "め": "메", "も": "모",
        "や": "야", "ゆ": "유", "よ": "요",
        "ら": "라", "り": "리", "る": "루", "れ": "레", "ろ": "로",
        "わ": "와", "ゐ": "이", "ゑ": "에", "を": "오", "ん": "ㄴ",
        "ゔ": "부", "ぁ": "아", "ぃ": "이", "ぅ": "우", "ぇ": "에", "ぉ": "오"
    ]

    private static let vowels: [Character: Character] = {
        var map: [Character: Character] = [:]
        for c in "あかがさざただなはばぱまやらわ" { map[c] = "a" }
        for c in "いきぎしじちぢにひびぴみりゐ" { map[c] = "i" }
        for c in "うくぐすずつづぬふぶぷむゆるゔ" { map[c] = "u" }
        for c in "えけげせぜてでねへべぺめれゑ" { map[c] = "e" }
        for c in "おこごそぞとどのほぼぽもよろを" { map[c] = "o" }
        return map
    }()

    /// (syllable, vowel class)
    private static let digraphs: [String: (String, Character)] = [
        "きゃ": ("캬", "a"), "きゅ": ("큐", "u"), "きょ": ("쿄", "o"),
        "しゃ": ("샤", "a"), "しゅ": ("슈", "u"), "しょ": ("쇼", "o"),
        "ちゃ": ("차", "a"), "ちゅ": ("추", "u"), "ちょ": ("초", "o"),
        "にゃ": ("냐", "a"), "にゅ": ("뉴", "u"), "にょ": ("뇨", "o"),
        "ひゃ": ("햐", "a"), "ひゅ": ("휴", "u"), "ひょ": ("효", "o"),
        "みゃ": ("먀", "a"), "みゅ": ("뮤", "u"), "みょ": ("묘", "o"),
        "りゃ": ("랴", "a"), "りゅ": ("류", "u"), "りょ": ("료", "o"),
        "ぎゃ": ("갸", "a"), "ぎゅ": ("규", "u"), "ぎょ": ("교", "o"),
        "じゃ": ("자", "a"), "じゅ": ("주", "u"), "じょ": ("조", "o"),
        "びゃ": ("뱌", "a"), "びゅ": ("뷰", "u"), "びょ": ("뵤", "o"),
        "ぴゃ": ("퍄", "a"), "ぴゅ": ("퓨", "u"), "ぴょ": ("표", "o"),
        "ふぁ": ("파", "a"), "ふぃ": ("피", "i"), "ふぇ": ("페", "e"), "ふぉ": ("포", "o"),
        "てぃ": ("티", "i"), "でぃ": ("디", "i"),
        "うぃ": ("위", "i"), "うぇ": ("웨", "e"), "うぉ": ("워", "o"),
        "しぇ": ("셰", "e"), "じぇ": ("제", "e"), "ちぇ": ("체", "e"),
        "ゔぁ": ("바", "a"), "ゔぃ": ("비", "i"), "ゔぇ": ("베", "e"), "ゔぉ": ("보", "o")
    ]

    private static let small: Set<Character> = ["ゃ", "ゅ", "ょ", "ぁ", "ぃ", "ぅ", "ぇ", "ぉ"]

    private static let punctuation: [Character: String] = [
        "、": ", ", "。": ".", "､": ", ", "｡": ".",
        "！": "!", "？": "?", "!": "!", "?": "?",
        "「": "\"", "」": "\"", "『": "\"", "』": "\"",
        "（": "(", "）": ")", "…": "...", "・": " · ",
        "　": " ", "ー": "-", "〜": "~", "～": "~",
        "：": ": ", "；": "; "
    ]

    private static let codaIndex: [Character: UInt32] = ["ㄴ": 4, "ㅁ": 16, "ㅅ": 19, "ㅇ": 21]

    private static let particles: Set<String> = [
        "は", "が", "を", "に", "で", "と", "へ", "も", "の", "や", "か", "ね", "よ", "な",
        "から", "まで", "より", "だけ", "しか", "など", "ほど", "くらい", "こそ", "さえ",
        "でも", "って", "じゃ", "かな", "ので", "のに", "けど", "けれど", "ながら", "たり", "だり"
    ]

    private static let auxiliaries: Set<String> = [
        "でし", "です", "ます", "ました", "ません", "でしょう", "だろう", "た", "て", "だ",
        "だった", "れる", "られる", "せる", "させる", "たい", "ない", "ぬ", "よう", "らしい",
        "そう", "すぎる", "いる", "ある", "おく", "しまう", "みる", "くる", "いく", "ん"
    ]

    private static func isKanjiSurface(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        return text.allSatisfy { ch in
            guard let v = ch.unicodeScalars.first?.value else { return false }
            return (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v) || v == 0x3005
        }
    }

    private static func isParticle(_ token: Token) -> Bool {
        particles.contains(token.surface) || (token.surface == token.reading && particles.contains(token.reading))
    }

    private static func isAuxiliary(_ token: Token) -> Bool {
        auxiliaries.contains(token.surface) || auxiliaries.contains(token.reading)
    }

    public static func katakanaToHiragana(_ text: String) -> String {
        String(text.map { ch in
            guard let scalar = ch.unicodeScalars.first,
                  scalar.value >= 0x30A1, scalar.value <= 0x30F6,
                  let converted = UnicodeScalar(scalar.value - 0x60) else { return ch }
            return Character(converted)
        })
    }

    private static func isHangulSyllable(_ ch: Character) -> Bool {
        guard let value = ch.unicodeScalars.first?.value else { return false }
        return value >= 0xAC00 && value <= 0xD7A3
    }

    private static func hangulIndex(_ ch: Character) -> UInt32? {
        guard let value = ch.unicodeScalars.first?.value, value >= 0xAC00, value <= 0xD7A3 else { return nil }
        return value - 0xAC00
    }

    private static func addCoda(_ text: String, _ coda: Character) -> String {
        guard let last = text.last, isHangulSyllable(last), let index = hangulIndex(last), index % 28 == 0,
              let codaValue = codaIndex[coda], let scalar = UnicodeScalar(0xAC00 + index + codaValue) else {
            return text
        }
        return String(text.dropLast()) + String(Character(scalar))
    }

    /// Transcribes a kana reading. `particle` forces は→와, へ→에, を→오.
    public static func transcribe(_ reading: String, particle: Bool = false) -> String {
        if particle {
            switch reading {
            case "は": return "와"
            case "へ": return "에"
            case "を": return "오"
            default: break
            }
        }

        let chars = Array(katakanaToHiragana(reading))
        var out = ""
        var previousVowel: Character?
        var i = 0

        while i < chars.count {
            let ch = chars[i]

            if let mark = punctuation[ch] {
                // A long mark directly after a vowel is already covered by kana rules,
                // but katakana loanwords use ー explicitly.
                out += mark
                previousVowel = nil
                i += 1
                continue
            }

            if ch == "っ" {
                out = addCoda(out, "ㅅ")
                previousVowel = nil
                i += 1
                continue
            }

            if ch == "ん" {
                if let last = out.last, isHangulSyllable(last), let idx = hangulIndex(last), idx % 28 == 0 {
                    out = addCoda(out, "ㄴ")
                } else {
                    out += "ㄴ"
                }
                previousVowel = nil
                i += 1
                continue
            }

            if i + 1 < chars.count {
                let pair = String(chars[i...i + 1])
                if let (syllable, vowel) = digraphs[pair] {
                    out += syllable
                    previousVowel = vowel
                    i += 2
                    continue
                }
            }

            if let syllable = syllables[ch] {
                // Long vowels: おう/おお/えい/いい/ああ/うう.
                if let previous = previousVowel {
                    let isLong = (ch == "う" && previous == "o")
                        || (ch == "お" && previous == "o")
                        || (ch == "い" && previous == "e")
                        || (ch == "い" && previous == "i")
                        || (ch == "あ" && previous == "a")
                        || (ch == "え" && previous == "e")
                        || (ch == "う" && previous == "u")
                    if isLong {
                        out += "-"
                        previousVowel = nil
                        i += 1
                        continue
                    }
                }
                out += syllable
                previousVowel = vowels[ch]
                i += 1
                continue
            }

            if small.contains(ch), let syllable = syllables[ch] {
                out += syllable
                previousVowel = vowels[ch]
                i += 1
                continue
            }

            out.append(ch)
            previousVowel = nil
            i += 1
        }

        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Transcribes a token stream, preserving punctuation and particle readings.
    /// Adds light bunsetsu spacing so the Korean line is readable without inventing words.
    public static func transcribe(tokens: [Token]) -> String {
        var out = ""
        var previous: Token?
        var lastWasPunctuation = false

        for token in tokens {
            let surface = token.surface
            let reading = token.reading.isEmpty ? surface : token.reading

            if reading.count == 1, let mark = punctuation[reading.first!] {
                out += mark
                lastWasPunctuation = true
                previous = token
                continue
            }
            if surface.count == 1, let mark = punctuation[surface.first!], !syllables.keys.contains(surface.first!) {
                out += mark
                lastWasPunctuation = true
                previous = token
                continue
            }

            let particle = (surface == reading) && (surface == "は" || surface == "へ" || surface == "を")
            let currentIsParticle = isParticle(token)
            let currentIsAuxiliary = isAuxiliary(token)
            let previousIsAuxiliary = previous.map(isAuxiliary) ?? false
            let compoundKanji = previous.map { isKanjiSurface($0.surface) } == true && isKanjiSurface(surface)

            if !out.isEmpty, !lastWasPunctuation, !currentIsParticle, !currentIsAuxiliary,
               !previousIsAuxiliary, !compoundKanji {
                out += " "
            }

            out += transcribe(reading, particle: particle)
            lastWasPunctuation = false
            previous = token
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
