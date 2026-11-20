import Foundation

enum LogLevel: String {
    case info = "INFO"
    case warn = "WARN"
    case error = "ERROR"
    case perf = "PERF"
    case cache = "CACHE"
}

struct LogEntry: Identifiable, Hashable {
    let id = UUID()
    let date: Date
    let level: LogLevel
    let feature: String
    let message: String
    let code: String?
}

@MainActor
final class DebugLogStore: ObservableObject {
    static let shared = DebugLogStore()
    @Published private(set) var entries: [LogEntry] = []

    func append(_ entry: LogEntry) {
        entries.insert(entry, at: 0)
        if entries.count > 500 {
            entries.removeLast(entries.count - 500)
        }
    }

    func clear() {
        entries.removeAll()
    }

    var errorCount: Int {
        entries.filter { $0.level == .error }.count
    }
}

enum DebugLogger {
    static func info(_ feature: String, _ message: String) {
        log(.info, feature, message)
    }

    static func warn(_ feature: String, _ message: String, code: String? = nil) {
        log(.warn, feature, message, code: code)
    }

    static func error(_ feature: String, _ message: String, code: String) {
        log(.error, feature, message, code: code)
    }

    static func perf(_ feature: String, _ message: String) {
        log(.perf, feature, message)
    }

    static func cache(_ feature: String, _ message: String) {
        log(.cache, feature, message)
    }

    static func log(_ level: LogLevel, _ feature: String, _ message: String, code: String? = nil) {
        let safeMessage = mask(message)
        let suffix = code.map { " code=\($0)" } ?? ""
        let line = "[\(level.rawValue)] [\(feature)] \(safeMessage)\(suffix)"
        print(line)
        let entry = LogEntry(
            date: Date(),
            level: level,
            feature: feature,
            message: safeMessage,
            code: code
        )
        Task { @MainActor in
            DebugLogStore.shared.append(entry)
        }
    }

    /// [HARD] never print credentials or tokens.
    private static func mask(_ text: String) -> String {
        let patterns = [
            "(?i)(token|key|secret|password|authorization|bearer)([=:\\s]+)([^\\s,;]+)"
        ]
        var result = text
        for pattern in patterns {
            result = result.replacingOccurrences(
                of: pattern,
                with: "$1$2***",
                options: .regularExpression
            )
        }
        return result
    }
}
