import Foundation

/// OpenAI-compatible chat client used by both remote providers and local Ollama.
/// Ollama is called through its OpenAI-compatible `/v1/chat/completions` endpoint.
public struct TranslationProviderClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - Translation

    public func translate(
        _ texts: [String],
        provider: TranslationProvider,
        apiKey: String
    ) async throws -> [String] {
        guard provider.type != .appleFM else { throw TranslationProviderError.notConfigured }
        let cleaned = texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !cleaned.isEmpty else { return [] }
        guard provider.isConfigured else { throw TranslationProviderError.notConfigured }

        var output: [String] = []
        let limits = provider.type == .ollama ? (maxItems: 10, maxChars: 3_000) : (maxItems: 20, maxChars: 6_000)
        for chunk in Self.chunks(cleaned, maxItems: limits.maxItems, maxChars: limits.maxChars) {
            output.append(contentsOf: try await translateChunk(chunk, provider: provider, apiKey: apiKey))
        }
        return output
    }

    private func translateChunk(
        _ texts: [String],
        provider: TranslationProvider,
        apiKey: String
    ) async throws -> [String] {
        var request = try Self.makeChatRequest(texts: texts, provider: provider, apiKey: apiKey)
        request.timeoutInterval = 180
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw TranslationProviderError.http(status) }
        guard let content = Self.responseText(data) else {
            throw TranslationProviderError.emptyResponse
        }
        return try Self.parseTranslations(content, expected: texts.count)
    }

    // MARK: - Models

    public func fetchModels(provider: TranslationProvider, apiKey: String) async throws -> [String] {
        guard let url = TranslationEndpoint.models(for: provider) else {
            throw TranslationProviderError.notConfigured
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if provider.type == .openAICompatible, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        Self.applyUserAgent(to: &request)

        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw TranslationProviderError.http(status) }
        let models = Self.parseModels(data, type: provider.type)
        guard !models.isEmpty else { throw TranslationProviderError.modelsUnavailable }
        return models
    }

    // MARK: - Request building (testable)

    static func makeChatRequest(
        texts: [String],
        provider: TranslationProvider,
        apiKey: String
    ) throws -> URLRequest {
        guard let url = TranslationEndpoint.chat(for: provider) else {
            throw TranslationProviderError.notConfigured
        }
        let model = provider.model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else { throw TranslationProviderError.notConfigured }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if provider.type == .openAICompatible, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        Self.applyUserAgent(to: &request)

        let userContent = (try? JSONEncoder().encode(texts))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        let payload: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": systemPrompt(count: texts.count)],
                ["role": "user", "content": userContent]
            ],
            "temperature": 0.2,
            "stream": false
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }

    static func systemPrompt(count: Int) -> String {
        """
        You are a professional Japanese-to-Korean translator.
        Translate every string in the user's JSON array from Japanese to Korean.
        Write natural, idiomatic Korean for a general reader. Avoid literal word-for-word phrasing, but never add or omit information.
        Keep names, numbers, and formatting. Do not translate URLs.
        Return only a JSON object: {"translations": ["...", "..."]}.
        The array must contain exactly \(count) strings in the same order as the input. No markdown, no commentary.
        """
    }

    static func applyUserAgent(to request: inout URLRequest) {
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0.1"
        request.setValue("QuickHeadline/\(version)", forHTTPHeaderField: "User-Agent")
    }

    /// Splits long articles so one request stays small enough for local models.
    static func chunks(_ texts: [String], maxItems: Int = 20, maxChars: Int = 6_000) -> [[String]] {
        var result: [[String]] = []
        var current: [String] = []
        var chars = 0
        for text in texts {
            if !current.isEmpty && (current.count >= maxItems || chars + text.count > maxChars) {
                result.append(current)
                current = []
                chars = 0
            }
            current.append(text)
            chars += text.count
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    // MARK: - Response parsing (testable)

    static func responseText(_ data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let first = choices.first else { return nil }
        if let message = first["message"] as? [String: Any],
           let content = message["content"] as? String {
            return content
        }
        if let text = first["text"] as? String { return text }
        return nil
    }

    static func parseTranslations(_ content: String, expected: Int) throws -> [String] {
        let text = stripCodeFence(content)
        if let object = firstJSONObject(in: text),
           let data = object.data(using: .utf8),
           let payload = try? JSONDecoder().decode(TranslationsPayload.self, from: data),
           payload.translations.count == expected {
            return try validated(payload.translations, expected: expected)
        }
        if let array = firstJSONArray(in: text),
           let data = array.data(using: .utf8),
           let values = try? JSONDecoder().decode([String].self, from: data),
           values.count == expected {
            return try validated(values, expected: expected)
        }
        let lines = text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { cleanLine(String($0)) }
            .filter { !$0.isEmpty }
        if lines.count == expected {
            return try validated(lines, expected: expected)
        }
        if lines.count != expected { throw TranslationProviderError.countMismatch }
        throw TranslationProviderError.invalidFormat
    }

    static func parseModels(_ data: Data, type: TranslationProviderType) -> [String] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        var names: [String] = []
        if type == .ollama {
            for item in (json["models"] as? [[String: Any]]) ?? [] {
                if let name = item["name"] as? String { names.append(name) }
                else if let id = item["id"] as? String { names.append(id) }
            }
        } else {
            for item in (json["data"] as? [[String: Any]]) ?? [] {
                if let id = item["id"] as? String { names.append(id) }
            }
            if names.isEmpty {
                for item in (json["models"] as? [[String: Any]]) ?? [] {
                    if let id = item["id"] as? String { names.append(id) }
                }
            }
        }
        var seen = Set<String>()
        return names
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
            .sorted()
    }

    // MARK: - Helpers

    private struct TranslationsPayload: Decodable {
        let translations: [String]
    }

    private static func validated(_ values: [String], expected: Int) throws -> [String] {
        guard values.count == expected else { throw TranslationProviderError.countMismatch }
        let trimmed = values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !trimmed.contains(where: \.isEmpty) else { throw TranslationProviderError.invalidFormat }
        return trimmed
    }

    private static func stripCodeFence(_ value: String) -> String {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix("```") else { return text }
        if let firstNewline = text.firstIndex(of: "\n") {
            text = String(text[text.index(after: firstNewline)...])
        }
        if let fence = text.range(of: "```", options: .backwards) {
            text = String(text[..<fence.lowerBound])
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func firstJSONObject(in text: String) -> String? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end else {
            return nil
        }
        return String(text[start...end])
    }

    private static func firstJSONArray(in text: String) -> String? {
        guard let start = text.firstIndex(of: "["), let end = text.lastIndex(of: "]"), start < end else {
            return nil
        }
        return String(text[start...end])
    }

    private static func cleanLine(_ line: String) -> String {
        var value = line.trimmingCharacters(in: .whitespacesAndNewlines)
        value = value.replacingOccurrences(
            of: #"^\s*(?:[-*•]|\d+\s*[.)|:])\s*"#,
            with: "",
            options: .regularExpression
        )
        value = value.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
