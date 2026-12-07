import Foundation

/// 비공식 웹 번역 엔진(구글·엣지·파파고) 클라이언트.
///
/// 원본은 ZenChat-09의 `WebTranslateClient`(Safari 유저스크립트 이식)다.
/// macOS에는 CORS가 없으므로 `URLSession`으로 직접 호출한다. 번역할 문단은
/// 각 서비스 서버로 전송되며, 응답이 비었거나 이미 한국어로 감지된 문단은
/// 원문을 그대로 둔다. API 키·모델·주소는 쓰지 않는다.
enum WebTranslateClient {
    enum Engine: Equatable, Sendable {
        case google
        case edge
        case papago

        /// 원본 유저스크립트 `BATCH_LIMITS`와 같다.
        var maxTexts: Int { 40 }
        var maxChars: Int { 4_000 }

        /// 원본 `TR_PARALLEL`과 같다. 파파고는 한 요청에 한 덩어리라 직렬이다.
        var parallel: Int { self == .papago ? 1 : 2 }

        var timeout: TimeInterval { self == .papago ? 25 : 20 }
    }

    private struct ChunkResult: Sendable {
        let index: Int
        let values: [String]
    }

    /// 엔진 하나로 문단들을 번역한다. 반환 배열은 보낸 순서와 같고,
    /// 건너뛴 문단은 원문이 그대로 들어 있다.
    static func translate(
        _ texts: [String],
        engine: Engine,
        onRequest: (@Sendable (Int) -> Void)? = nil
    ) async throws -> [String] {
        let chunks = chunk(texts, maxTexts: engine.maxTexts, maxChars: engine.maxChars)
        var outputs = texts
        var start = 0
        while start < chunks.count {
            let end = min(start + engine.parallel, chunks.count)
            let batch = Array(chunks[start..<end])
            let results = try await withThrowingTaskGroup(
                of: ChunkResult.self,
                returning: [ChunkResult].self
            ) { group in
                for (offset, chunk) in batch.enumerated() {
                    let slice = chunk.map { texts[$0] }
                    group.addTask {
                        onRequest?(slice.count)
                        let translated = try await run(slice, engine: engine)
                        return ChunkResult(index: start + offset, values: translated)
                    }
                }
                var collected: [ChunkResult] = []
                for try await result in group { collected.append(result) }
                return collected
            }
            for result in results {
                for (offset, index) in chunks[result.index].enumerated() {
                    outputs[index] = result.values[offset]
                }
            }
            start = end
        }
        return outputs
    }

    // MARK: - 청킹

    /// 엔진 상한(문단 수·글자 수)에 맞춰 순서를 유지한 채 나눈다.
    private static func chunk(
        _ texts: [String],
        maxTexts: Int,
        maxChars: Int
    ) -> [[Int]] {
        var chunks: [[Int]] = []
        var current: [Int] = []
        var chars = 0
        for (index, text) in texts.enumerated() {
            let length = text.count
            if !current.isEmpty, current.count >= maxTexts || chars + length > maxChars {
                chunks.append(current)
                current = []
                chars = 0
            }
            current.append(index)
            chars += length
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks
    }

    // MARK: - 엔진

    private static func run(
        _ texts: [String],
        engine: Engine
    ) async throws -> [String] {
        switch engine {
        case .google: return try await google(texts)
        case .edge: return try await edge(texts)
        case .papago: return try await papago(texts)
        }
    }

    /// 구글 — `q` 폼 필드를 문단마다 반복한다. 응답은 `[[번역, 감지언어], …]`.
    private static func google(_ texts: [String]) async throws -> [String] {
        var query = URLComponents()
        query.queryItems = texts.map { URLQueryItem(name: "q", value: $0) }
        let body = Data((query.percentEncodedQuery ?? "").utf8)
        let payload = try await post(
            "https://translate.googleapis.com/translate_a/t?client=gtx&sl=auto&tl=ko",
            body: body,
            contentType: "application/x-www-form-urlencoded; charset=UTF-8",
            timeout: Engine.google.timeout
        )
        guard let parsed = parseGoogle(payload, texts: texts) else {
            throw TranslationProviderError.invalidFormat
        }
        return parsed
    }

    /// 구글 응답 `[[번역, 감지언어], …]`. 형식이 어긋나면 nil.
    static func parseGoogle(_ payload: Data, texts: [String]) -> [String]? {
        guard
            let root = try? JSONSerialization.jsonObject(with: payload) as? [Any],
            root.count == texts.count
        else { return nil }

        var outputs = texts
        for (index, item) in root.enumerated() {
            let pair = item as? [Any] ?? [item, ""]
            let language = pair.count > 1 ? pair[1] as? String : nil
            let value = pair.first as? String
            if language == "ko" || value?.isEmpty != false { continue }
            outputs[index] = value ?? texts[index]
        }
        return outputs
    }

    /// 엣지 — 본문은 문자열 배열 JSON, 응답은 문단별 객체 배열.
    private static func edge(_ texts: [String]) async throws -> [String] {
        let body = try JSONSerialization.data(withJSONObject: texts)
        let payload = try await post(
            "https://edge.microsoft.com/translate/translatetext?from=&to=ko&isEnterpriseClient=false",
            body: body,
            contentType: "application/json",
            timeout: Engine.edge.timeout
        )
        guard let parsed = parseEdge(payload, texts: texts) else {
            throw TranslationProviderError.invalidFormat
        }
        return parsed
    }

    /// 엣지 응답 — 문단별 `{"translations":[{"text": …}]}`. 문단 하나면 객체로도 온다.
    static func parseEdge(_ payload: Data, texts: [String]) -> [String]? {
        guard let decoded = try? JSONSerialization.jsonObject(with: payload) else {
            return nil
        }
        let root = decoded as? [Any] ?? [decoded]
        guard root.count == texts.count else { return nil }

        var outputs = texts
        for (index, item) in root.enumerated() {
            let object = item as? [String: Any]
            let translations = object?["translations"] as? [[String: Any]]
            let value = translations?.first?["text"] as? String
            if value?.isEmpty != false { continue }
            outputs[index] = value ?? texts[index]
        }
        return outputs
    }

    /// 파파고 — 한 요청에 한 덩어리. 문단을 `\n\n`로 이어 보내고 경계로 다시 나눈다.
    /// 경계가 사라지면 문단별로 순차 재요청한다(유저스크립트와 같은 안전망).
    private static func papago(_ texts: [String]) async throws -> [String] {
        let normalized = texts.map { normalize($0) }
        let joined = try await papagoPost(normalized.joined(separator: "\n\n"))
        if joined.language == "ko" {
            return texts
        }

        let parts = splitParagraphs(joined.text)
        if parts.count == texts.count {
            return merged(parts, originals: texts)
        }

        var outputs = texts
        for (index, text) in normalized.enumerated() {
            let single = try await papagoPost(text)
            if single.language == "ko" || single.text.isEmpty { continue }
            outputs[index] = single.text
        }
        return outputs
    }

    private struct PapagoResponse {
        let text: String
        let language: String?
    }

    private static func papagoPost(_ text: String) async throws -> PapagoResponse {
        var query = URLComponents()
        query.queryItems = [
            URLQueryItem(name: "source", value: "auto"),
            URLQueryItem(name: "target", value: "ko"),
            URLQueryItem(name: "text", value: text),
            URLQueryItem(name: "dict", value: "false"),
            URLQueryItem(name: "useGlossary", value: "false"),
            URLQueryItem(name: "honorific", value: "false"),
            URLQueryItem(name: "dictDisplay", value: "30"),
            URLQueryItem(name: "usageAgreed", value: "false")
        ]
        let body = Data((query.percentEncodedQuery ?? "").utf8)
        let payload = try await post(
            "https://papago.naver.com/api/text/translation",
            body: body,
            contentType: "application/x-www-form-urlencoded; charset=UTF-8",
            timeout: Engine.papago.timeout,
            headers: [
                "Referer": "https://papago.naver.com/",
                "Origin": "https://papago.naver.com"
            ]
        )

        struct Response: Decodable {
            let srcLangType: String?
            let translatedText: String?
        }
        guard
            let decoded = try? JSONDecoder().decode(Response.self, from: payload),
            let translated = decoded.translatedText
        else { throw TranslationProviderError.invalidFormat }
        return PapagoResponse(text: translated, language: decoded.srcLangType)
    }

    private static func normalize(_ text: String) -> String {
        text.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )
    }

    static func splitParagraphs(_ text: String) -> [String] {
        text
            .replacingOccurrences(of: "\\n{2,}", with: "\n\n", options: .regularExpression)
            .components(separatedBy: "\n\n")
    }

    static func merged(_ translated: [String], originals: [String]) -> [String] {
        var outputs = originals
        for (index, value) in translated.enumerated() where index < outputs.count {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            outputs[index] = value
        }
        return outputs
    }

    // MARK: - HTTP

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
                + "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
            "Accept": "*/*",
            "Accept-Language": "ko-KR,ko;q=0.9,en;q=0.8"
        ]
        return URLSession(configuration: config)
    }()

    private static func post(
        _ url: String,
        body: Data,
        contentType: String,
        timeout: TimeInterval,
        headers: [String: String] = [:]
    ) async throws -> Data {
        guard let target = URL(string: url) else {
            throw TranslationProviderError.notConfigured
        }
        var request = URLRequest(url: target)
        request.httpMethod = "POST"
        request.httpBody = body
        request.timeoutInterval = timeout
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw TranslationProviderError.emptyResponse
            }
            guard http.statusCode == 200 else {
                throw TranslationProviderError.http(http.statusCode)
            }
            return data
        } catch let error as TranslationProviderError {
            throw error
        } catch {
            throw TranslationProviderError.network
        }
    }
}

extension TranslationProviderType {
    var webEngine: WebTranslateClient.Engine? {
        switch self {
        case .googleWeb: return .google
        case .edgeWeb: return .edge
        case .papagoWeb: return .papago
        case .appleFM, .ollama, .openAICompatible: return nil
        }
    }
}
