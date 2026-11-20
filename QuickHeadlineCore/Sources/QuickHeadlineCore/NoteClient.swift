import Foundation

public enum NoteError: Error, LocalizedError, Sendable {
    case invalidURL
    case http(Int)
    case rateLimited
    case offline
    case parsing(String)
    case notModified

    public var errorDescription: String? {
        switch self {
        case .invalidURL: return "note.com 주소를 확인해 주세요."
        case .http(let code): return "note.com이 응답하지 않았어요. (\(code))"
        case .rateLimited: return "잠시 요청이 많았어요. 조금 뒤에 다시 시도합니다."
        case .offline: return "인터넷에 연결되어 있지 않아요."
        case .parsing: return "글을 읽는 중 문제가 생겼어요."
        case .notModified: return "새 글이 없어요."
        }
    }

    public var code: String {
        switch self {
        case .invalidURL: return "E-MACOS-NET-0001"
        case .http: return "E-MACOS-NET-0002"
        case .rateLimited: return "E-MACOS-NET-0003"
        case .offline: return "E-MACOS-NET-0004"
        case .parsing: return "E-MACOS-RENDER-0201"
        case .notModified: return "E-MACOS-NET-0005"
        }
    }
}

public struct FeedResult: Sendable {
    public var items: [FeedItem]
    public var etag: String?
    public var notModified: Bool

    public init(items: [FeedItem], etag: String?, notModified: Bool = false) {
        self.items = items
        self.etag = etag
        self.notModified = notModified
    }
}

public struct ArticleFetchResult: Sendable {
    public var article: ExtractedArticle
    public var rawHTML: String
    public var etag: String?

    public init(article: ExtractedArticle, rawHTML: String, etag: String?) {
        self.article = article
        self.rawHTML = rawHTML
        self.etag = etag
    }
}

/// Single-queue note.com client: 1.5s spacing, 3 attempts, conditional GET.
public actor NoteClient {
    public static let userAgent = "QuickHeadline/0.1 (macOS; +https://github.com/Borasarang/QuickHeadline)"
    public static let minimumInterval: TimeInterval = 1.5

    private let session: URLSession
    private let minInterval: TimeInterval
    private var lastRequestAt: [String: Date] = [:]

    public init(minInterval: TimeInterval = NoteClient.minimumInterval) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 40
        config.httpAdditionalHeaders = [
            "User-Agent": NoteClient.userAgent,
            "Accept": "application/rss+xml, text/html;q=0.9, */*;q=0.8"
        ]
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
        self.minInterval = minInterval
    }

    private func acceptLanguage(_ language: ContentLanguage) -> String {
        switch language {
        case .japanese: return "ja,en;q=0.8,ko;q=0.7"
        case .english: return "en-US,en;q=0.9,ko;q=0.7"
        }
    }

    public func fetchFeed(rssURL: URL, etag: String? = nil, language: ContentLanguage = .japanese) async throws -> FeedResult {
        var request = URLRequest(url: rssURL)
        request.setValue(acceptLanguage(language), forHTTPHeaderField: "Accept-Language")
        if let etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        let (data, response) = try await perform(request)
        if response.statusCode == 304 {
            return FeedResult(items: [], etag: etag, notModified: true)
        }
        let items = RSSParser.parse(data: data)
        guard !items.isEmpty else { throw NoteError.parsing("RSS에 글이 없습니다.") }
        return FeedResult(
            items: items,
            etag: response.value(forHTTPHeaderField: "ETag"),
            notModified: false
        )
    }

    public func fetchArticle(url: URL, language: ContentLanguage = .japanese) async throws -> ArticleFetchResult {
        var request = URLRequest(url: url)
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        request.setValue(acceptLanguage(language), forHTTPHeaderField: "Accept-Language")
        let (data, response) = try await perform(request)
        guard let html = String(data: data, encoding: .utf8) else {
            throw NoteError.parsing("본문 인코딩을 읽을 수 없습니다.")
        }
        let article = ArticleExtractor.extract(html: html, url: url)
        guard !article.body.isEmpty else {
            throw NoteError.parsing("본문을 찾지 못했습니다.")
        }
        return ArticleFetchResult(
            article: article,
            rawHTML: html,
            etag: response.value(forHTTPHeaderField: "ETag")
        )
    }

    // MARK: - Request

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let host = request.url?.host?.lowercased() ?? ""
        var attempt = 0
        while true {
            try await throttle(host: host)
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw NoteError.parsing("HTTP 응답이 아닙니다.")
                }
                switch http.statusCode {
                case 200...299, 304:
                    return (data, http)
                case 429:
                    throw NoteError.rateLimited
                case 500...599:
                    throw NoteError.http(http.statusCode)
                default:
                    throw NoteError.http(http.statusCode)
                }
            } catch let error as NoteError {
                if case .http(let code) = error, code >= 400, code < 500, code != 429 {
                    throw error
                }
                if attempt >= 2 { throw error }
                attempt += 1
                try? await Task.sleep(nanoseconds: UInt64(pow(2.0, Double(attempt)) * 1_000_000_000))
            } catch {
                if attempt >= 2 {
                    if (error as? URLError)?.code == .notConnectedToInternet { throw NoteError.offline }
                    throw NoteError.offline
                }
                attempt += 1
                try? await Task.sleep(nanoseconds: UInt64(pow(2.0, Double(attempt)) * 1_000_000_000))
            }
        }
    }

    private func throttle(host: String) async throws {
        // note.com만 1.5초를 지키고, 일반 사이트는 0.6초로 수집 속도를 확보한다.
        let interval = host.contains("note.com") ? minInterval : min(0.6, minInterval)
        if let last = lastRequestAt[host] {
            let delta = Date().timeIntervalSince(last)
            if delta < interval {
                let ns = UInt64((interval - delta) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ns)
            }
        }
        lastRequestAt[host] = Date()
    }
}
