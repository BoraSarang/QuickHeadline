import Foundation
import CoreFoundation
import NaturalLanguage

public struct RubyRun: Codable, Hashable, Sendable, Identifiable {
    public var id: String { text + "|" + (ruby ?? "") + "|" + String(offset) }
    public var text: String
    public var ruby: String?
    public var offset: Int

    public init(text: String, ruby: String?, offset: Int = 0) {
        self.text = text
        self.ruby = ruby
        self.offset = offset
    }
}

/// Japanese tokenization + furigana using the system dictionary.
public enum FuriganaEngine {
    private static let locale = NSLocale(localeIdentifier: "ja") as CFLocale

    public static func tokenize(_ text: String) -> [Token] {
        tokenize(text, language: .japanese)
    }

    public static func tokenize(_ text: String, language: ContentLanguage) -> [Token] {
        guard !text.isEmpty else { return [] }
        switch language {
        case .japanese:
            return tokenizeJapanese(text)
        case .english:
            return tokenizeEnglish(text)
        }
    }

    private static func tokenizeEnglish(_ text: String) -> [Token] {
        var tokens: [Token] = []
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let surface = String(text[range])
            if !surface.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                tokens.append(Token(surface: surface, reading: surface))
            }
            return true
        }
        if tokens.isEmpty { tokens = [Token(surface: text, reading: text)] }
        return tokens
    }

    private static func tokenizeJapanese(_ text: String) -> [Token] {
        let ns = text as NSString
        guard let tokenizer = CFStringTokenizerCreate(
            nil,
            text as CFString,
            CFRangeMake(0, ns.length),
            kCFStringTokenizerUnitWordBoundary,
            locale
        ) else { return [Token(surface: text, reading: text)] }

        var tokens: [Token] = []
        while CFStringTokenizerAdvanceToNextToken(tokenizer) != [] {
            let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            guard range.location != kCFNotFound, range.length > 0 else { continue }
            let surface = ns.substring(with: NSRange(location: range.location, length: range.length))
            let latin = CFStringTokenizerCopyCurrentTokenAttribute(
                tokenizer,
                kCFStringTokenizerAttributeLatinTranscription
            ) as? String
            var reading = latin?.applyingTransform(.latinToHiragana, reverse: false) ?? surface
            if reading.isEmpty { reading = surface }
            // Punctuation and symbols often come back as half-width marks.
            if reading.contains("､") || reading.contains("｡") || reading.contains("･") {
                reading = surface
            }
            tokens.append(Token(surface: surface, reading: reading))
        }
        if tokens.isEmpty { tokens = [Token(surface: text, reading: text)] }
        return tokens
    }

    public static func reading(for text: String) -> String {
        reading(for: text, language: .japanese)
    }

    public static func reading(for text: String, language: ContentLanguage) -> String {
        guard language.usesFurigana else { return "" }
        return tokenize(text, language: language).map { token in
            let isPunctuation = token.surface.count == 1 && token.surface.rangeOfCharacter(from: .punctuationCharacters) != nil
            if isPunctuation { return token.surface }
            return token.reading.isEmpty ? token.surface : token.reading
        }.joined()
    }

    /// Splits a token into a base run plus furigana, keeping common okurigana outside the ruby.
    public static func rubyRuns(for text: String) -> [RubyRun] {
        rubyRuns(for: text, language: .japanese)
    }

    public static func rubyRuns(for text: String, language: ContentLanguage) -> [RubyRun] {
        guard language.usesFurigana else {
            return [RubyRun(text: text, ruby: nil, offset: 0)]
        }
        let tokens = tokenize(text, language: language)
        var runs: [RubyRun] = []
        var offset = 0
        for token in tokens {
            let surfaceChars = Array(token.surface)
            let readingChars = Array(token.reading)
            let isKanaOnly = surfaceChars.allSatisfy { ch in
                guard let v = ch.unicodeScalars.first?.value else { return false }
                return (0x3040...0x30FF).contains(v) || ch == "ー"
            }
            let isPunctuation = surfaceChars.count == 1 && token.surface.rangeOfCharacter(from: .punctuationCharacters) != nil
            let isAscii = surfaceChars.allSatisfy { $0.isASCII }

            if isKanaOnly || isPunctuation || isAscii || token.reading == token.surface || readingChars.isEmpty {
                runs.append(RubyRun(text: token.surface, ruby: nil, offset: offset))
                offset += token.surface.count
                continue
            }

            // Common suffix (okurigana) stays on the baseline.
            var suffix = 0
            while suffix < surfaceChars.count - 1,
                  suffix < readingChars.count - 1,
                  surfaceChars[surfaceChars.count - 1 - suffix] == readingChars[readingChars.count - 1 - suffix] {
                suffix += 1
            }

            if suffix > 0 {
                let baseCount = surfaceChars.count - suffix
                let base = String(surfaceChars[0..<baseCount])
                let ruby = String(readingChars[0..<max(0, readingChars.count - suffix)])
                if !base.isEmpty, !ruby.isEmpty, ruby != base {
                    runs.append(RubyRun(text: base, ruby: ruby, offset: offset))
                    offset += base.count
                } else {
                    runs.append(RubyRun(text: base, ruby: nil, offset: offset))
                    offset += base.count
                }
                let tail = String(surfaceChars[baseCount...])
                if !tail.isEmpty {
                    runs.append(RubyRun(text: tail, ruby: nil, offset: offset))
                    offset += tail.count
                }
            } else if token.reading != token.surface {
                runs.append(RubyRun(text: token.surface, ruby: token.reading, offset: offset))
                offset += token.surface.count
            } else {
                runs.append(RubyRun(text: token.surface, ruby: nil, offset: offset))
                offset += token.surface.count
            }
        }
        return runs
    }
}
