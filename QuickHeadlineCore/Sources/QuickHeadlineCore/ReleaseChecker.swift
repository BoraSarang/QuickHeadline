import Foundation

/// GitHub Releases `releases/latest` 응답 중 앱이 쓰는 필드만 담는다.
public struct GitHubRelease: Codable, Sendable, Equatable {
    public let tagName: String
    public let htmlURL: String
    public let name: String?
    /// 릴리스 노트(마크다운).
    public let body: String?

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case name
        case body
    }

    public init(tagName: String, htmlURL: String, name: String? = nil, body: String? = nil) {
        self.tagName = tagName
        self.htmlURL = htmlURL
        self.name = name
        self.body = body
    }
}

public enum ReleaseCheckError: Error, Equatable, Sendable {
    /// 저장소에 게시된 릴리스가 하나도 없을 때(API 404).
    case noPublishedRelease
    /// 그 밖의 HTTP 오류.
    case httpStatus(Int)
    case invalidResponse
    case decodingFailed
}

extension ReleaseCheckError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .noPublishedRelease:
            return "게시된 릴리스가 없어요."
        case .httpStatus(let code):
            return "릴리스 정보를 받지 못했어요. (HTTP \(code))"
        case .invalidResponse:
            return "릴리스 정보를 확인할 수 없어요."
        case .decodingFailed:
            return "릴리스 정보를 읽지 못했어요."
        }
    }
}

/// 새 버전이 있으면 알려 주는 값. 인앱 설치 없이 릴리스 페이지로 안내한다.
public struct AvailableUpdate: Equatable, Sendable {
    public let tag: String
    public let htmlURL: String
    public let notes: String

    public init(tag: String, htmlURL: String, notes: String) {
        self.tag = tag
        self.htmlURL = htmlURL
        self.notes = notes
    }

    /// `v` 접두사를 뺀 표시용 버전.
    public var version: String {
        ReleaseChecker.normalizedVersion(tag)
    }
}

public enum UpdateState: Equatable, Sendable {
    case idle
    case checking
    case upToDate
    case updateAvailable(AvailableUpdate)
    case unavailable(String)
}

public enum UpdateCheckFrequency: String, CaseIterable, Identifiable, Codable, Sendable {
    case atLaunch
    case daily
    case weekly
    case never

    public var id: String { rawValue }
}

public enum ReleaseChecker {
    /// 업데이트를 배포하는 GitHub 저장소.
    public static let repository = "BoraSarang/QuickHeadline"

    /// 최신 릴리스 하나를 가져온다. 릴리스가 0개면 404이므로 전용 에러로 구분한다.
    public static func fetchLatest(currentVersion: String? = nil) async throws -> GitHubRelease {
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            throw ReleaseCheckError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("QuickHeadline/\(currentVersion ?? "0")", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 12

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ReleaseCheckError.invalidResponse
        }
        if http.statusCode == 404 {
            throw ReleaseCheckError.noPublishedRelease
        }
        guard (200...299).contains(http.statusCode) else {
            throw ReleaseCheckError.httpStatus(http.statusCode)
        }
        do {
            return try JSONDecoder().decode(GitHubRelease.self, from: data)
        } catch {
            throw ReleaseCheckError.decodingFailed
        }
    }

    /// `v0.2.0` 같은 태그가 `0.1.0`보다 새 버전인지 숫자 단위로 비교한다.
    public static func isNewer(tag: String, than current: String) -> Bool {
        let candidate = numericComponents(tag)
        let installed = numericComponents(current)
        let count = max(candidate.count, installed.count)
        guard count > 0 else { return false }
        for index in 0..<count {
            let new = index < candidate.count ? candidate[index] : 0
            let old = index < installed.count ? installed[index] : 0
            if new != old { return new > old }
        }
        return false
    }

    /// `v0.2.0` → `0.2.0`.
    public static func normalizedVersion(_ tag: String) -> String {
        var value = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("v") || value.hasPrefix("V") {
            value.removeFirst()
        }
        return value
    }

    static func numericComponents(_ version: String) -> [Int] {
        var text = normalizedVersion(version)
        // `0.2.0-rc1`, `0.2.0 (12)` 같은 꼬리는 버전 비교에서 무시한다.
        if let cut = text.firstIndex(where: { $0 == "-" || $0 == " " || $0 == "(" }) {
            text = String(text[..<cut])
        }
        return text.split(separator: ".").map { part in
            let digits = part.prefix(while: { $0.isNumber })
            return Int(digits) ?? 0
        }
    }
}
