import Foundation

/// 일본어 관용구 한 항목. 오프라인 번들 `idioms.json`에서 읽는다.
public struct Idiom: Codable, Hashable, Sendable, Identifiable {
    public var id: String { term }
    public var term: String
    public var reading: String
    public var meaning: String

    public init(term: String, reading: String, meaning: String) {
        self.term = term
        self.reading = reading
        self.meaning = meaning
    }

    private enum CodingKeys: String, CodingKey {
        case term
        case reading
        case meaning
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        term = try c.decode(String.self, forKey: .term)
        reading = try c.decodeIfPresent(String.self, forKey: .reading) ?? ""
        meaning = try c.decodeIfPresent(String.self, forKey: .meaning) ?? ""
    }
}

/// 문장 안에서 찾은 관용구. `range`는 원문 `text` 기준 UTF-16 범위다.
public struct IdiomMatch: Hashable, Sendable, Identifiable {
    public var id: String { "\(idiom.term)|\(range.location)" }
    public var idiom: Idiom
    public var surface: String
    public var range: NSRange

    public init(idiom: Idiom, surface: String, range: NSRange) {
        self.idiom = idiom
        self.surface = surface
        self.range = range
    }
}

/// 표기·읽기 사전을 첫 글자 인덱스로 묶어 두고, 문장을 한 번만 훑어
/// 가장 긴 일치를 고른다. 공백(전각 포함)과 전각 ASCII는 정규화한다.
public struct IdiomDictionary: Sendable {
    public static let shared = IdiomDictionary.bundled()

    public let entries: [Idiom]

    private struct Bucket: Sendable {
        let idiom: Idiom
        let characters: [Character]
    }

    private let buckets: [Character: [Bucket]]

    public init(entries: [Idiom]) {
        self.entries = entries
        var index: [Character: [Bucket]] = [:]
        for idiom in entries {
            let characters = Self.normalize(idiom.term).characters
            guard let first = characters.first else { continue }
            index[first, default: []].append(Bucket(idiom: idiom, characters: characters))
        }
        for key in index.keys {
            index[key]?.sort {
                if $0.characters.count != $1.characters.count {
                    return $0.characters.count > $1.characters.count
                }
                return $0.idiom.term < $1.idiom.term
            }
        }
        self.buckets = index
    }

    /// 앱 번들에 포함된 `idioms.json`을 읽는다. 실패하면 빈 사전이 된다.
    public static func bundled() -> IdiomDictionary {
        guard let url = Bundle.module.url(forResource: "idioms", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(Payload.self, from: data)
        else {
            return IdiomDictionary(entries: [])
        }
        return IdiomDictionary(entries: payload.entries)
    }

    public func matches(in text: String) -> [IdiomMatch] {
        guard !buckets.isEmpty else { return [] }
        let normalized = Self.normalize(text)
        let characters = normalized.characters
        guard !characters.isEmpty else { return [] }

        var results: [IdiomMatch] = []
        var seen = Set<String>()
        var index = 0
        while index < characters.count {
            guard let candidates = buckets[characters[index]] else {
                index += 1
                continue
            }
            var matched: Bucket?
            for candidate in candidates {
                let length = candidate.characters.count
                guard index + length <= characters.count else { continue }
                var equal = true
                for offset in 0..<length where characters[index + offset] != candidate.characters[offset] {
                    equal = false
                    break
                }
                if equal {
                    matched = candidate
                    break
                }
            }

            if let matched {
                if seen.insert(matched.idiom.term).inserted {
                    let start = normalized.indices[index]
                    let last = normalized.indices[index + matched.characters.count - 1]
                    let end = text.index(after: last)
                    results.append(
                        IdiomMatch(
                            idiom: matched.idiom,
                            surface: String(text[start..<end]),
                            range: NSRange(start..<end, in: text)
                        )
                    )
                }
                index += matched.characters.count
            } else {
                index += 1
            }
        }
        return results
    }

    /// 글 전체에서 등장 순서대로 중복 없이 모은다.
    public func uniqueIdioms(in sentences: [String]) -> [Idiom] {
        var seen = Set<String>()
        var result: [Idiom] = []
        for sentence in sentences {
            for match in matches(in: sentence) where seen.insert(match.idiom.term).inserted {
                result.append(match.idiom)
            }
        }
        return result
    }

    // MARK: - Normalization

    private struct NormalizedText {
        var characters: [Character]
        var indices: [String.Index]
    }

    private static func normalize(_ text: String) -> NormalizedText {
        var characters: [Character] = []
        var indices: [String.Index] = []
        characters.reserveCapacity(text.count)
        indices.reserveCapacity(text.count)

        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(after: index)
            if let character = normalizedCharacter(text[index]) {
                characters.append(character)
                indices.append(index)
            }
            index = next
        }
        return NormalizedText(characters: characters, indices: indices)
    }

    private static func normalizedCharacter(_ character: Character) -> Character? {
        if character.isWhitespace { return nil }
        guard character.unicodeScalars.count == 1, let scalar = character.unicodeScalars.first else {
            return character
        }
        let value = scalar.value
        if (0xFF01...0xFF5E).contains(value), let converted = Unicode.Scalar(value - 0xFEE0) {
            return Character(converted)
        }
        return character
    }

    private struct Payload: Decodable {
        var version: Int?
        var entries: [Idiom]
    }
}
