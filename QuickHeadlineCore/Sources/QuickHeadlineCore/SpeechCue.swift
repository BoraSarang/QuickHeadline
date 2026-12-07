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
/// - Edge 의 WordBoundary 는 `はし` + `゙め`처럼 결합 문자를 단어 중간에서
///   쪼개거나, `で`를 `て`로 적는 경우가 있다. 그래서 비교용 문자열은
///   NFD 로 분해해 결합 문자를 떼고, 작은 가나를 큰 가나로 접은 뒤
///   공백·문장부호를 무시한다. 반환 범위는 항상 원문 UTF-16 좌표다.
public enum SpeechCueMapper {
    public static func ranges(cues: [SpeechCue], in text: String) -> [NSRange?] {
        let index = NormalizedText(text)
        var cursor = TextCursor()
        return cues.map { cue in
            guard let match = index.match(cue.text, from: cursor) else { return nil }
            cursor = match.cursor
            return match.range
        }
    }

    public static func tokenRanges(in text: String, tokens: [Token]) -> [NSRange] {
        let index = NormalizedText(text)
        var cursor = TextCursor()
        return tokens.map { token in
            guard let match = index.match(token.surface, from: cursor) else {
                return NSRange(location: cursor.raw, length: 0)
            }
            cursor = match.cursor
            return match.range
        }
    }

    // MARK: - Matching

    private struct TextCursor {
        /// 원문 UTF-16 오프셋.
        var raw = 0
        /// 정규화 단위 배열에서의 위치.
        var unit = 0
    }

    private struct Match {
        var range: NSRange
        var cursor: TextCursor
    }

    /// 원문을 비교용 단위로 바꾼 인덱스. 각 단위는 원문 UTF-16 범위를 기억한다.
    private struct NormalizedText {
        struct Unit {
            var scalar: UnicodeScalar
            var start: Int
            var end: Int
        }

        let source: NSString
        let units: [Unit]
        let length: Int

        init(_ text: String) {
            let ns = text as NSString
            source = ns
            length = ns.length
            var units: [Unit] = []
            ns.enumerateSubstrings(
                in: NSRange(location: 0, length: ns.length),
                options: [.byComposedCharacterSequences]
            ) { substring, range, _, _ in
                guard let substring else { return }
                for scalar in substring.decomposedStringWithCanonicalMapping.unicodeScalars {
                    guard !SpeechCueMapper.isComparableIgnorable(scalar) else { continue }
                    for folded in SpeechCueMapper.foldedScalars(scalar)
                    where !CharacterSet.punctuationCharacters.contains(folded) {
                        units.append(Unit(scalar: folded, start: range.location, end: NSMaxRange(range)))
                    }
                }
            }
            self.units = units
        }

        func match(_ needleText: String, from cursor: TextCursor) -> Match? {
            let needle = Needle(needleText)
            if !needle.units.isEmpty, let found = find(needle.units, from: cursor.unit) {
                var next = cursor
                next.unit = found.unitEnd
                next.raw = NSMaxRange(found.range)
                return Match(range: found.range, cursor: next)
            }

            // 문장부호만 있는 토큰(`。` 등)은 정규화 단위가 비어 있다.
            // 이때만 원문에서 그대로 찾는다.
            guard !needle.literal.isEmpty else { return nil }
            let start = min(max(0, cursor.raw), length)
            let remaining = NSRange(location: start, length: length - start)
            let found = source.range(
                of: needle.literal,
                options: [.caseInsensitive],
                range: remaining
            )
            guard found.location != NSNotFound else { return nil }
            var next = cursor
            next.raw = NSMaxRange(found)
            next.unit = unitIndex(atOrAfter: next.raw)
            return Match(range: found, cursor: next)
        }

        private func find(
            _ needle: [UnicodeScalar],
            from start: Int
        ) -> (range: NSRange, unitEnd: Int)? {
            guard !needle.isEmpty, start >= 0, start < units.count,
                  needle.count <= units.count - start else { return nil }
            let lastStart = units.count - needle.count
            var i = start
            while i <= lastStart {
                var matched = true
                for j in 0..<needle.count where units[i + j].scalar != needle[j] {
                    matched = false
                    break
                }
                if matched {
                    let first = units[i]
                    let last = units[i + needle.count - 1]
                    return (NSRange(location: first.start, length: last.end - first.start), i + needle.count)
                }
                i += 1
            }
            return nil
        }

        private func unitIndex(atOrAfter raw: Int) -> Int {
            var low = 0
            var high = units.count
            while low < high {
                let mid = low + (high - low) / 2
                if units[mid].end <= raw {
                    low = mid + 1
                } else {
                    high = mid
                }
            }
            return low
        }
    }

    /// 비교에 쓸 토큰 문자열. 공백은 버리고, 문장부호만으로 된 토큰은 그대로 둔다.
    private struct Needle {
        var units: [UnicodeScalar]
        var literal: String

        init(_ text: String) {
            literal = text.trimmingCharacters(in: .whitespacesAndNewlines)
            var scalars: [UnicodeScalar] = []
            for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars {
                guard !SpeechCueMapper.isComparableIgnorable(scalar) else { continue }
                scalars.append(contentsOf: SpeechCueMapper.foldedScalars(scalar))
            }
            let punctuationOnly = !scalars.isEmpty
                && scalars.allSatisfy { CharacterSet.punctuationCharacters.contains($0) }
            units = punctuationOnly
                ? scalars
                : scalars.filter { !CharacterSet.punctuationCharacters.contains($0) }
        }
    }

    // MARK: - Normalization

    private static func isComparableIgnorable(_ scalar: UnicodeScalar) -> Bool {
        CharacterSet.whitespacesAndNewlines.contains(scalar)
            || CharacterSet.nonBaseCharacters.contains(scalar)
    }

    private static func foldedScalars(_ scalar: UnicodeScalar) -> [UnicodeScalar] {
        let mapped = smallToLarge(scalar)
        return Array(String(Character(mapped)).lowercased().unicodeScalars)
            .filter { !CharacterSet.nonBaseCharacters.contains($0) }
    }

    /// 작은 가나를 큰 가나로 접는다. 발화 경계가 `っ`/`つ`를 혼동해도 같은 단어로 본다.
    private static func smallToLarge(_ scalar: UnicodeScalar) -> UnicodeScalar {
        let pairs: [UInt32: UInt32] = [
            0x3041: 0x3042, 0x3043: 0x3044, 0x3045: 0x3046, 0x3047: 0x3048,
            0x3049: 0x304A, 0x3063: 0x3064, 0x3083: 0x3084, 0x3085: 0x3086,
            0x3087: 0x3088, 0x308E: 0x308F, 0x3095: 0x304B, 0x3096: 0x3051,
            0x30A1: 0x30A2, 0x30A3: 0x30A4, 0x30A5: 0x30A6, 0x30A7: 0x30A8,
            0x30A9: 0x30AA, 0x30C3: 0x30C4, 0x30E3: 0x30E4, 0x30E5: 0x30E6,
            0x30E7: 0x30E8, 0x30EE: 0x30EF, 0x30F5: 0x30AB, 0x30F6: 0x30B1
        ]
        guard let mapped = pairs[scalar.value], let result = UnicodeScalar(mapped) else {
            return scalar
        }
        return result
    }
}
