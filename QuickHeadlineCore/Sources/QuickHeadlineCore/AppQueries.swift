import Foundation

/// 읽기 목록에서 다음 글을 고르는 규칙.
///
/// 리더는 피드에서 고른 글뿐 아니라 플로팅 카드·최근 글에서도 열린다.
/// 그래서 현재 탭 언어가 아니라 **읽는 글의 언어**를 기준으로 같은 언어 안에서만
/// 다음 글을 넘긴다. 제목 뜻이 아직 없는 글은 목록에서 건너뛴다.
public enum ArticleQueue {
    public static func next(after article: Article, in articles: [Article]) -> Article? {
        let sorted = articles
            .filter { $0.language == article.language && !$0.titleMeaning.isEmpty }
            .sorted { $0.publishedAt > $1.publishedAt }
        guard let index = sorted.firstIndex(where: { $0.id == article.id }) else {
            return sorted.first
        }
        let next = index + 1
        return next < sorted.count ? sorted[next] : nil
    }
}

/// 플로팅 카드에 띄울 글을 고르는 규칙.
///
/// 같은 언어의 글 중에서 카테고리 일치 → 제목 뜻 준비 → 언어 일치 순으로
/// 후보를 넓혀 가고, 최근 노출된 글은 창(window) 안에서는 다시 쓰지 않는다.
public enum ExposurePicker {
    public static let defaultRecentWindow: TimeInterval = 7 * 86_400

    public static func nextArticle(
        language: ContentLanguage,
        categories: [String],
        articles: [Article],
        exposures: [ExposureEvent],
        now: Date = Date(),
        recentWindow: TimeInterval = defaultRecentWindow
    ) -> Article? {
        let sorted = articles.sorted { $0.publishedAt > $1.publishedAt }
        let inCategory = sorted.filter {
            $0.language == language && categories.contains($0.category)
        }
        let ready = sorted.filter {
            $0.language == language && !$0.titleMeaning.isEmpty
        }
        let pools = [
            inCategory.filter { !$0.titleMeaning.isEmpty },
            ready,
            inCategory,
            sorted.filter { $0.language == language }
        ]
        guard let candidates = pools.first(where: { !$0.isEmpty }) else { return nil }
        let cutoff = now.addingTimeInterval(-recentWindow)
        let recent = Set(exposures.filter { $0.shownAt > cutoff }.map(\.articleID))
        return candidates.first(where: { !recent.contains($0.id) })
    }
}

/// 전체 글자 커버리지 요약.
public struct CoverageSummary: Equatable, Sendable {
    public var collected: Int
    public var known: Int
    public var percent: Double

    public init(collected: Int, known: Int, percent: Double) {
        self.collected = collected
        self.known = known
        self.percent = percent
    }
}

public enum CoverageCalculator {
    public static func summary(articles: [Article], known: Set<String>) -> CoverageSummary {
        var collected: Set<String> = []
        for article in articles {
            collected.formUnion(article.uniqueCharacters)
        }
        let hit = collected.intersection(known)
        let percent = collected.isEmpty ? 0 : Double(hit.count) / Double(collected.count) * 100
        return CoverageSummary(collected: collected.count, known: hit.count, percent: percent)
    }
}

/// 카테고리별 글 수 집계.
public enum CategoryTally {
    public static func counts(articles: [Article]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for article in articles {
            counts[article.category, default: 0] += 1
        }
        return counts
    }

    public static func top(articles: [Article], fallback: String = "—") -> String {
        counts(articles: articles).max { $0.value < $1.value }?.key ?? fallback
    }
}
