import Foundation

/// The day's round. Everyone with the same available games sees the same mode
/// on the same day; the rotation is deterministic so reopening the app does
/// not change the invitation.
public struct DailyChallenge: Equatable, Sendable {
    public var dateKey: String
    public var mode: GameMode

    public init(dateKey: String, mode: GameMode) {
        self.dateKey = dateKey
        self.mode = mode
    }

    public static func dateKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 0
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Days since the reference date, used as the rotation index. Counting whole
    /// calendar days keeps the rotation stable across DST changes.
    public static func dayIndex(for date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: date)
        let reference = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        return calendar.dateComponents([.day], from: reference, to: start).day ?? 0
    }

    public static func today(
        available: [GameMode],
        date: Date = Date(),
        calendar: Calendar = .current
    ) -> DailyChallenge? {
        let modes = GameMode.allCases.filter { available.contains($0) }
        guard !modes.isEmpty else { return nil }
        let day = dayIndex(for: date, calendar: calendar)
        let index = ((day % modes.count) + modes.count) % modes.count
        return DailyChallenge(
            dateKey: dateKey(for: date, calendar: calendar),
            mode: modes[index]
        )
    }
}
