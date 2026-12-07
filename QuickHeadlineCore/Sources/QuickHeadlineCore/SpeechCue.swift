import Foundation

/// Edge TTS WordBoundary 하나. 시간은 합성된 오디오 기준 초 단위다.
public struct SpeechCue: Codable, Hashable, Sendable {
    public var start: TimeInterval
    public var end: TimeInterval
    public var text: String

    public init(start: TimeInterval, end: TimeInterval, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}

/// `tts/<cache key>.json` 사이드카. 구버전 캐시에는 이 파일이 없을 수 있다.
public struct SpeechTiming: Codable, Sendable {
    public var cues: [SpeechCue]

    public init(cues: [SpeechCue]) {
        self.cues = cues
    }
}

/// 발화 경계(단어)와 본문 문자 위치를 순서대로 맞춘다.
///
/// - Edge 는 단어 텍스트만 주므로 문장 안에서 앞에서부터 차례로 찾는다.
/// - Apple 은 UTF-16 범위를 직접 주므로 이 매퍼를 쓰지 않는다.
/// - 영어 토큰은 사이의 공백을 포함하지 않으므로 토큰 범위 계산 때 공백을 건너뛴다.
public enum SpeechCueMapper {
    public static func ranges(cues: [SpeechCue], in text: String) -> [NSRange?] {
        let string = text as NSString
        var cursor = 0
        return cues.map { cue in
            let needle = cue.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !needle.isEmpty, cursor < string.length else { return nil }
            let remaining = NSRange(location: cursor, length: string.length - cursor)
            var found = string.range(of: needle, options: [.caseInsensitive], range: remaining)
            if found.location == NSNotFound {
                found = rangeIgnoringWhitespace(needle, in: string, from: cursor)
            }
            guard found.location != NSNotFound else { return nil }
            cursor = found.location + found.length
            return found
        }
    }

    public static func tokenRanges(in text: String, tokens: [Token]) -> [NSRange] {
        let string = text as NSString
        var cursor = 0
        return tokens.map { token in
            let surface = token.surface
            guard !surface.isEmpty else { return NSRange(location: cursor, length: 0) }
            while cursor < string.length, isWhitespace(string.character(at: cursor)) {
                cursor += 1
            }
            let remaining = NSRange(location: cursor, length: string.length - cursor)
            var found = string.range(of: surface, options: [], range: remaining)
            if found.location == NSNotFound {
                found = string.range(of: surface, options: [.caseInsensitive], range: remaining)
            }
            if found.location == NSNotFound {
                found = rangeIgnoringWhitespace(surface, in: string, from: cursor)
            }
            guard found.location != NSNotFound else {
                return NSRange(location: cursor, length: 0)
            }
            cursor = found.location + found.length
            return found
        }
    }

    /// 공백·줄바꿈만 다른 경우를 위한 보조 매칭. 원문 UTF-16 오프셋으로 되돌린다.
    private static func rangeIgnoringWhitespace(
        _ needle: String,
        in string: NSString,
        from start: Int
    ) -> NSRange {
        let compactNeedle = needle.filter { !$0.isWhitespace }.lowercased()
        guard !compactNeedle.isEmpty else { return NSRange(location: NSNotFound, length: 0) }

        let haystack = string.substring(from: start)
        var compact = ""
        var offsets: [Int] = []
        var utf16 = start
        for character in haystack {
            if !character.isWhitespace {
                compact.append(character)
                offsets.append(utf16)
            }
            utf16 += character.utf16.count
        }
        guard let match = compact.lowercased().range(of: compactNeedle) else {
            return NSRange(location: NSNotFound, length: 0)
        }
        let lower = compact.distance(from: compact.startIndex, to: match.lowerBound)
        let upper = compact.distance(from: compact.startIndex, to: match.upperBound)
        guard lower < offsets.count else { return NSRange(location: NSNotFound, length: 0) }
        let location = offsets[lower]
        let end = upper < offsets.count ? offsets[upper] : utf16
        return NSRange(location: location, length: max(0, end - location))
    }

    private static func isWhitespace(_ unit: unichar) -> Bool {
        guard let scalar = UnicodeScalar(unit) else { return false }
        return CharacterSet.whitespacesAndNewlines.contains(scalar)
    }
}
