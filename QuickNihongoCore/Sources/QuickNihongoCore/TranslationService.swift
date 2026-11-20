import Foundation
#if canImport(Translation)
import Translation
#endif

/// On-device Japanese → Korean translation with an in-memory cache.
/// Returns nil when the system language pack is unavailable or the session fails;
/// the app then keeps the Japanese line and shows a quiet "번역 준비 중" state.
public actor TranslationService {
    private var cache: [String: String] = [:]
    private var session: AnyObject?
    private var available: Bool?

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
    }

    public func isAvailable() async -> Bool {
        if let available { return available }
        #if canImport(Translation)
        let status = await LanguageAvailability().status(
            from: Locale.Language(identifier: "ja"),
            to: Locale.Language(identifier: "ko")
        )
        let ok = status == .installed
        available = ok
        return ok
        #else
        available = false
        return false
        #endif
    }

    public func translate(_ text: String) async -> String? {
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        if let hit = cache[key] { return hit }
        #if canImport(Translation)
        guard await isAvailable() else { return nil }
        do {
            let s: TranslationSession
            if let existing = session as? TranslationSession {
                s = existing
            } else {
                let created = TranslationSession(
                    installedSource: Locale.Language(identifier: "ja"),
                    target: Locale.Language(identifier: "ko")
                )
                session = created
                s = created
            }
            let response = try await s.translate(key)
            let value = response.targetText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty {
                cache[key] = value
                return value
            }
        } catch {
            return nil
        }
        #endif
        return nil
    }

    public func translateBatch(_ texts: [String], limit: Int = 24) async -> [String: String] {
        var out: [String: String] = [:]
        for text in texts.prefix(limit) {
            let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if let hit = cache[key] {
                out[key] = hit
                continue
            }
            if let value = await translate(key) {
                out[key] = value
            }
        }
        return out
    }
}
