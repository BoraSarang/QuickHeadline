import Foundation
import NaturalLanguage

/// 영어 3줄의 가운데 줄에 쓸 핵심 단어를 고른다.
/// 문장당 최대 3개, 명사·동사·형용사만, 불용어 제외.
public enum GlossaryBuilder {
    public static let stopWords: Set<String> = [
        "the", "and", "for", "are", "but", "not", "you", "all", "any", "can",
        "had", "her", "was", "one", "our", "out", "day", "get", "has", "him",
        "his", "how", "its", "may", "new", "now", "old", "see", "two", "who",
        "boy", "did", "she", "use", "way", "will", "with", "have", "this",
        "that", "from", "they", "been", "were", "said", "each", "which",
        "their", "there", "would", "about", "could", "other", "into", "than",
        "then", "them", "these", "some", "what", "when", "your", "more",
        "most", "also", "just", "over", "such", "only", "very", "well",
        "even", "back", "after", "before", "because", "while", "where",
        "through", "between", "under", "again", "here", "why", "let", "put",
        "say", "says", "said", "like", "make", "made", "much", "many", "own",
        "off", "still", "being", "does", "doing", "done", "went", "come",
        "came", "take", "took", "give", "gave", "want", "need", "know",
        "think", "look", "first", "last", "long", "little", "right", "good",
        "great", "best", "better", "ever", "every", "never", "often", "really",
        "thing", "things", "people", "time", "year", "years", "week", "weeks",
        "day", "days", "today", "tomorrow", "yesterday", "morning", "evening",
        "one", "ones", "part", "way", "ways", "lot", "bit", "something",
        "someone", "anything", "everything", "nothing", "around", "without",
        "within", "along", "across", "during", "since", "until", "though",
        "although", "however", "therefore", "instead", "rather", "quite",
        "perhaps", "maybe", "almost", "enough", "another", "same", "different"
    ]

    public static func candidates(in text: String, limit: Int = 3) -> [String] {
        guard limit > 0, !text.isEmpty else { return [] }
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = text
        var results: [String] = []
        var seen = Set<String>()
        let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace, .omitOther, .joinNames]

        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .lexicalClass,
            options: options
        ) { tag, range in
            guard let tag, [.noun, .verb, .adjective].contains(tag) else { return true }
            let word = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = word.lowercased()
            guard word.count >= 3,
                  !stopWords.contains(lower),
                  word.allSatisfy({ $0.isLetter || $0 == "-" || $0 == "'" }),
                  seen.insert(lower).inserted else {
                return true
            }
            results.append(word)
            return results.count < limit
        }
        return results
    }
}
