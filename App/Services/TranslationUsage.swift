import Foundation
import QuickHeadlineCore

/// AI 번역 호출 사용량. `data.json`(20MB)과 분리한 작은 파일에 기록해
/// 저장 비용을 늘리지 않고 요청별·시간별 합계를 남긴다.
@MainActor
final class TranslationUsageStore: ObservableObject {
    static let shared = TranslationUsageStore()

    struct Bucket: Codable, Equatable, Sendable {
        var calls: Int = 0
        var items: Int = 0

        mutating func add(_ count: Int) {
            calls += 1
            items += count
        }
    }

    struct Call: Codable, Identifiable, Sendable {
        var id: UUID = UUID()
        var date: Date
        var kind: String
        var count: Int
        var provider: String
        var providerType: String
        var language: String
    }

    /// 원격·웹 엔진이 실패해 Apple 폴백으로 넘어간 사건. 호출 합계와 섞지 않고
    /// 별도 버킷에 남겨 엔진별 실패율을 리포트에서 볼 수 있게 한다.
    struct Failure: Codable, Identifiable, Sendable {
        var id: UUID = UUID()
        var date: Date
        var kind: String
        var count: Int
        var provider: String
        var providerType: String
        var language: String
        var reason: String
    }

    struct Snapshot: Codable, Sendable {
        var version: Int = 1
        var byKind: [String: Bucket] = [:]
        /// "종류|yyyy-MM-dd" 키. 오늘 요청별 합계를 최근 목록 길이와 무관하게 센다.
        var byKindDay: [String: Bucket] = [:]
        var byProvider: [String: Bucket] = [:]
        var byLanguage: [String: Bucket] = [:]
        var byHour: [String: Bucket] = [:]
        var byDay: [String: Bucket] = [:]
        var recent: [Call] = []
        /// 프로바이더별 실패 건수. `calls`는 실패 횟수, `items`는 영향받은 항목 수.
        var byFailure: [String: Bucket] = [:]
        /// "프로바이더|yyyy-MM-dd" 키. 오늘 실패를 최근 목록 길이와 무관하게 센다.
        var byFailureDay: [String: Bucket] = [:]
        var recentFailures: [Failure] = []

        init() {}

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
            byKind = try c.decodeIfPresent([String: Bucket].self, forKey: .byKind) ?? [:]
            byKindDay = try c.decodeIfPresent([String: Bucket].self, forKey: .byKindDay) ?? [:]
            byProvider = try c.decodeIfPresent([String: Bucket].self, forKey: .byProvider) ?? [:]
            byLanguage = try c.decodeIfPresent([String: Bucket].self, forKey: .byLanguage) ?? [:]
            byHour = try c.decodeIfPresent([String: Bucket].self, forKey: .byHour) ?? [:]
            byDay = try c.decodeIfPresent([String: Bucket].self, forKey: .byDay) ?? [:]
            recent = try c.decodeIfPresent([Call].self, forKey: .recent) ?? []
            byFailure = try c.decodeIfPresent([String: Bucket].self, forKey: .byFailure) ?? [:]
            byFailureDay = try c.decodeIfPresent([String: Bucket].self, forKey: .byFailureDay) ?? [:]
            recentFailures = try c.decodeIfPresent([Failure].self, forKey: .recentFailures) ?? []
        }
    }

    struct Row: Identifiable, Equatable {
        let id: String
        let calls: Int
        let items: Int
    }

    static let kindOrder = ["title", "body", "glossary", "word", "test", "other"]

    @Published private(set) var snapshot: Snapshot
    private var saveTask: Task<Void, Never>?

    private init() {
        if let url = try? Self.fileURL(),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(Snapshot.self, from: data) {
            snapshot = decoded
        } else {
            snapshot = Snapshot()
        }
    }

    // MARK: - Recording

    func record(_ info: TranslationRequestInfo) {
        record(
            kind: info.kind,
            count: info.count,
            provider: info.providerName.isEmpty ? info.providerType.rawValue : info.providerName,
            providerType: info.providerType.rawValue,
            language: info.language.rawValue,
            date: info.date
        )
    }

    func record(
        kind: String,
        count: Int,
        provider: String,
        providerType: String,
        language: String,
        date: Date = Date()
    ) {
        guard count > 0 else { return }
        let normalized = Self.kindOrder.contains(kind) ? kind : "other"
        let day = QNDate.dayKey(date)
        var copy = snapshot
        copy.byKind[normalized, default: Bucket()].add(count)
        copy.byKindDay["\(normalized)|\(day)", default: Bucket()].add(count)
        copy.byProvider[provider, default: Bucket()].add(count)
        copy.byLanguage[language, default: Bucket()].add(count)
        copy.byHour[Self.hourKey(date), default: Bucket()].add(count)
        copy.byDay[day, default: Bucket()].add(count)
        copy.recent.insert(
            Call(
                date: date,
                kind: normalized,
                count: count,
                provider: provider,
                providerType: providerType,
                language: language
            ),
            at: 0
        )
        if copy.recent.count > 400 {
            copy.recent.removeLast(copy.recent.count - 400)
        }
        snapshot = copy
        scheduleSave()
    }

    /// 원격·웹 엔진 실패를 기록한다. Apple 폴백이 성공해도 실패는 남겨
    /// 어떤 엔진이 자주 끊기는지 사용자가 리포트에서 확인할 수 있게 한다.
    func recordFailure(
        kind: String,
        count: Int,
        provider: String,
        providerType: String,
        language: String,
        reason: String,
        date: Date = Date()
    ) {
        guard count > 0 else { return }
        let normalized = Self.kindOrder.contains(kind) ? kind : "other"
        let name = provider.isEmpty ? providerType : provider
        var copy = snapshot
        copy.byFailure[name, default: Bucket()].add(count)
        copy.byFailureDay["\(name)|\(QNDate.dayKey(date))", default: Bucket()].add(count)
        copy.recentFailures.insert(
            Failure(
                date: date,
                kind: normalized,
                count: count,
                provider: name,
                providerType: providerType,
                language: language,
                reason: reason
            ),
            at: 0
        )
        if copy.recentFailures.count > 200 {
            copy.recentFailures.removeLast(copy.recentFailures.count - 200)
        }
        snapshot = copy
        scheduleSave()
    }

    // MARK: - Queries

    var todayTotals: (calls: Int, items: Int) {
        let bucket = snapshot.byDay[QNDate.dayKey()] ?? Bucket()
        return (bucket.calls, bucket.items)
    }

    var todayFailureTotals: (calls: Int, items: Int) {
        let day = QNDate.dayKey()
        return snapshot.byFailureDay.reduce(into: (0, 0)) { totals, entry in
            guard entry.key.hasSuffix("|\(day)") else { return }
            totals.calls += entry.value.calls
            totals.items += entry.value.items
        }
    }

    var totalTotals: (calls: Int, items: Int) {
        snapshot.byKind.values.reduce(into: (0, 0)) { totals, bucket in
            totals.calls += bucket.calls
            totals.items += bucket.items
        }
    }

    var todayRows: [Row] {
        let day = QNDate.dayKey()
        return Self.kindOrder.compactMap { kind in
            guard let bucket = snapshot.byKindDay["\(kind)|\(day)"], bucket.calls > 0 else {
                return nil
            }
            return Row(id: kind, calls: bucket.calls, items: bucket.items)
        }
    }

    var totalRows: [Row] {
        kinds.compactMap { kind in
            guard let bucket = snapshot.byKind[kind], bucket.calls > 0 else { return nil }
            return Row(id: kind, calls: bucket.calls, items: bucket.items)
        }
    }

    var providerRows: [Row] {
        snapshot.byProvider
            .filter { $0.value.calls > 0 }
            .map { Row(id: $0.key, calls: $0.value.calls, items: $0.value.items) }
            .sorted { $0.calls > $1.calls }
    }

    var failureRows: [Row] {
        snapshot.byFailure
            .filter { $0.value.calls > 0 }
            .map { Row(id: $0.key, calls: $0.value.calls, items: $0.value.items) }
            .sorted { $0.calls > $1.calls }
    }

    /// 최근 7일(오늘 포함) 일별 합계. 최신 날짜가 위.
    var dayRows: [(day: String, calls: Int, items: Int)] {
        let days = Set(snapshot.byDay.keys).sorted().suffix(7).reversed()
        return days.map { day in
            let bucket = snapshot.byDay[day] ?? Bucket()
            return (day, bucket.calls, bucket.items)
        }
    }

    /// 최근 24시간 시간별 합계. 최신 시간이 위.
    var hourRows: [(hour: String, calls: Int, items: Int)] {
        let hours = Set(snapshot.byHour.keys).sorted().suffix(24).reversed()
        return hours.map { hour in
            let bucket = snapshot.byHour[hour] ?? Bucket()
            return (hour, bucket.calls, bucket.items)
        }
    }

    var kinds: [String] {
        Self.kindOrder.filter { snapshot.byKind[$0]?.calls ?? 0 > 0 }
    }

    func kindTitle(_ kind: String) -> String {
        switch kind {
        case "title": return L("제목")
        case "body": return L("본문")
        case "glossary": return L("단어 뜻")
        case "word": return L("단어")
        case "test": return L("연결 테스트")
        default: return L("기타")
        }
    }

    // MARK: - Report

    func report() -> String {
        var lines: [String] = []
        lines.append("QuickHeadline AI 호출 리포트")
        lines.append("생성 \(Self.reportDate.string(from: Date())) · 누적 \(snapshot.byKind.values.reduce(0) { $0 + $1.calls })건")
        let today = todayTotals
        lines.append("오늘 \(today.calls)건 · \(today.items)개")
        lines.append("")
        lines.append("요청별")
        for row in totalRows {
            lines.append("  \(kindTitle(row.id)): \(row.calls)건 · \(row.items)개")
        }
        if !providerRows.isEmpty {
            lines.append("")
            lines.append("프로바이더별")
            for row in providerRows {
                lines.append("  \(row.id): \(row.calls)건 · \(row.items)개")
            }
        }
        if !failureRows.isEmpty {
            let today = todayFailureTotals
            lines.append("")
            lines.append("실패·폴백 (오늘 \(today.calls)건)")
            for row in failureRows {
                lines.append("  \(row.id): \(row.calls)건 · \(row.items)개")
            }
        }
        lines.append("")
        lines.append("최근 7일")
        for row in dayRows {
            lines.append("  \(row.day): \(row.calls)건 · \(row.items)개")
        }
        lines.append("")
        lines.append("최근 24시간")
        for row in hourRows {
            lines.append("  \(row.hour): \(row.calls)건 · \(row.items)개")
        }
        if !snapshot.recent.isEmpty {
            lines.append("")
            lines.append("최근 호출")
            for call in snapshot.recent.prefix(20) {
                lines.append(
                    "  \(Self.reportDate.string(from: call.date)) · \(kindTitle(call.kind)) \(call.count)개 · \(call.provider) · \(call.language)"
                )
            }
        }
        if !snapshot.recentFailures.isEmpty {
            lines.append("")
            lines.append("최근 실패")
            for failure in snapshot.recentFailures.prefix(10) {
                lines.append(
                    "  \(Self.reportDate.string(from: failure.date)) · \(kindTitle(failure.kind)) \(failure.count)개 · \(failure.provider) · \(failure.language) · \(failure.reason)"
                )
            }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Persistence

    func flush() {
        saveTask?.cancel()
        saveTask = nil
        saveNow()
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    private func saveNow() {
        guard let url = try? Self.fileURL() else { return }
        Self.prune(&snapshot)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(snapshot) else { return }
        do {
            try data.write(to: url, options: [.atomic])
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o600],
                ofItemAtPath: url.path
            )
        } catch {
            DebugLogger.error(
                "STORE",
                "AI 사용량 저장 실패 · \(error.localizedDescription)",
                code: "E-MACOS-STORE-0602"
            )
        }
    }

    /// 시간별·일별 버킷은 최근 구간만 남긴다. 누적 합계(byKind/byProvider)는 유지.
    private static func prune(_ snapshot: inout Snapshot) {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date()
        if let dayCutoffDate = calendar.date(byAdding: .day, value: -30, to: now) {
            let dayCutoff = QNDate.dayKey(dayCutoffDate)
            snapshot.byDay = snapshot.byDay.filter { $0.key >= dayCutoff }
            snapshot.byKindDay = snapshot.byKindDay.filter { entry in
                guard let day = entry.key.split(separator: "|").last else { return true }
                return day >= dayCutoff[...]
            }
            snapshot.byFailureDay = snapshot.byFailureDay.filter { entry in
                guard let day = entry.key.split(separator: "|").last else { return true }
                return day >= dayCutoff[...]
            }
        }
        if let hourCutoffDate = calendar.date(byAdding: .hour, value: -7 * 24, to: now) {
            let hourCutoff = hourKey(hourCutoffDate)
            snapshot.byHour = snapshot.byHour.filter { $0.key >= hourCutoff }
        }
    }

    private static func fileURL() throws -> URL {
        try QNPaths.appSupport().appendingPathComponent("translation-usage.json")
    }

    private static func hourKey(_ date: Date) -> String {
        hourFormatter.string(from: date)
    }

    private static let hourFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH"
        return f
    }()

    private static let reportDate: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()
}
