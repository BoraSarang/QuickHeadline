import Foundation
#if canImport(Translation)
import Translation
#endif

/// On-device translation to Korean with an in-memory cache.
/// Returns nil when the system language pack is unavailable or the session fails;
/// the app then keeps the source line and shows a quiet "번역 준비 중" state.
public actor TranslationService {
    private var cache: [String: String] = [:]
    private var sessions: [ContentLanguage: AnyObject] = [:]
    private var availability: [ContentLanguage: Bool] = [:]

    public init() {}

    public func seedCache(_ values: [String: String]) {
        for (key, value) in values where !key.isEmpty && !value.isEmpty {
            cache[key] = value
        }
    }

    public var cachedCount: Int { cache.count }

    /// Drops in-memory results so the next pass asks the engine again.
    public func clearCache() {
        cache.removeAll()
        sessions.removeAll()
        availability.removeAll()
    }

    public func isAvailable(for language: ContentLanguage = .japanese) async -> Bool {
        if let available = availability[language] { return available }
        #if canImport(Translation)
        let status = await LanguageAvailability().status(
            from: Locale.Language(identifier: language.translationSourceCode),
            to: Locale.Language(identifier: "ko")
        )
        let ok = status == .installed
        availability[language] = ok
        return ok
        #else
        availability[language] = false
        return false
        #endif
    }

    public func translate(_ text: String, language: ContentLanguage = .japanese) async -> String? {
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        let cacheKey = TranslationCache.key(key, language: language)
        if let hit = cache[cacheKey] { return hit }
        #if canImport(Translation)
        guard await isAvailable(for: language) else { return nil }
        do {
            let s: TranslationSession
            if let existing = sessions[language] as? TranslationSession {
                s = existing
            } else {
                let created = TranslationSession(
                    installedSource: Locale.Language(identifier: language.translationSourceCode),
                    target: Locale.Language(identifier: "ko")
                )
                sessions[language] = created
                s = created
            }
            let response = try await s.translate(key)
            let value = response.targetText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty {
                cache[cacheKey] = value
                return value
            }
        } catch {
            return nil
        }
        #endif
        return nil
    }

    public func translateBatch(_ texts: [String], language: ContentLanguage = .japanese, limit: Int = 24) async -> [String: String] {
        var out: [String: String] = [:]
        for text in texts.prefix(limit) {
            let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if let hit = cache[TranslationCache.key(key, language: language)] {
                out[key] = hit
                continue
            }
            if let value = await translate(key, language: language) {
                out[key] = value
            }
        }
        return out
    }
}

/// `data.translations` keys are language-scoped so Japanese and English text
/// cannot poison each other. Legacy v1 Japanese keys have no prefix and are
/// still readable until the next full retranslation rewrites them.
public enum TranslationCache {
    public static func key(_ text: String, language: ContentLanguage) -> String {
        "\(language.rawValue)|\(text)"
    }

    public static func lookup(_ translations: [String: String], text: String, language: ContentLanguage) -> String? {
        if let value = translations[key(text, language: language)] { return value }
        if language == .japanese { return translations[text] }
        return nil
    }

    /// 영어 단어 뜻은 문장 맥락으로 번역하므로 문장 번역과 섞이지 않게
    /// 별도 접두사를 쓴다. `en|term` 형식의 예전 단어 캐시는 읽지 않는다.
    public static func glossaryKey(_ term: String) -> String {
        "gl|en|\(term.lowercased())"
    }

    public static func glossaryLookup(_ translations: [String: String], term: String) -> String? {
        translations[Self.glossaryKey(term)]
    }

    /// 한 글을 다시 번역할 때 지워야 하는 캐시 키. 제목·문장과 (영어면)
    /// glossary만 포함하고 다른 글의 캐시는 건드리지 않는다.
    public static func articleCacheKeys(
        title: String,
        sentences: [String],
        glossaryTerms: Set<String>,
        language: ContentLanguage
    ) -> [String] {
        var keys = [key(title, language: language)]
        keys.append(contentsOf: sentences.map { key($0, language: language) })
        if language == .japanese {
            // 예전 캐시는 언어 접두사 없이 원문을 키로 썼다. `lookup`이 그 키로도
            // 찾으므로 함께 지워야 다시 번역한 글이 예전 뜻으로 되돌아가지 않는다.
            keys.append(title)
            keys.append(contentsOf: sentences)
        }
        if language == .english {
            keys.append(contentsOf: glossaryTerms.map { glossaryKey($0) })
        }
        return keys
    }

    /// glossary 후보 중 아직 뜻이 캐시되지 않은 단어가 있는지.
    /// 리더를 열 때마다 `NLTagger`를 다시 돌리지 않도록 후보 집합과 함께 쓴다.
    public static func hasMissingGlossary(
        _ terms: Set<String>,
        translations: [String: String]
    ) -> Bool {
        terms.contains { glossaryLookup(translations, term: $0) == nil }
    }
}
