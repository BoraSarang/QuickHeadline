import Foundation
import SwiftUI
import QuickHeadlineCore

/// Small, local record of what the games have given back: stars, the day's
/// stamp and (from GAMES v0.2 stage 2) cleared curated boards and bookmarks.
/// It lives in UserDefaults so `data.json` keeps its reading-only schema.
struct GameProgress: Codable, Equatable {
    var stars: Int = 0
    /// `yyyy-MM-dd` → mode that was finished that day.
    var dailyStamps: [String: String] = [:]
    var cleared: [String] = []
    var bookmarks: [String] = []

    func stamp(for dateKey: String) -> GameMode? {
        dailyStamps[dateKey].flatMap(GameMode.init(rawValue:))
    }
}

@MainActor
final class GameProgressStore: ObservableObject {
    static let shared = GameProgressStore()

    @Published private(set) var progress: GameProgress

    private let defaults: UserDefaults
    private let storageKey = "games.progress.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(GameProgress.self, from: data) {
            progress = decoded
        } else {
            progress = GameProgress()
        }
    }

    var stars: Int { progress.stars }

    func stamp(for dateKey: String) -> GameMode? {
        progress.stamp(for: dateKey)
    }

    /// Days of the month that already have a stamp, keyed by `dateKey`.
    func stamps(inMonthOf date: Date, calendar: Calendar = .current) -> [String: GameMode] {
        let prefix = String(DailyChallenge.dateKey(for: date, calendar: calendar).prefix(7))
        return progress.dailyStamps.reduce(into: [:]) { result, entry in
            guard entry.key.hasPrefix(prefix),
                  let mode = GameMode(rawValue: entry.value) else { return }
            result[entry.key] = mode
        }
    }

    /// Every finished round earns a star. Finishing the day's challenge also
    /// stamps today, once. Finishing a curated board marks it cleared. Returns
    /// true when the stamp was new.
    @discardableResult
    func record(
        mode: GameMode,
        dailyMode: GameMode?,
        dateKey: String,
        clearedBoardID: String? = nil
    ) -> Bool {
        progress.stars += 1
        if let clearedBoardID, !progress.cleared.contains(clearedBoardID) {
            progress.cleared.append(clearedBoardID)
        }
        var stamped = false
        if dailyMode == mode, progress.dailyStamps[dateKey] == nil {
            progress.dailyStamps[dateKey] = mode.rawValue
            stamped = true
        }
        save()
        return stamped
    }

    var clearedBoards: Set<String> { Set(progress.cleared) }

    func isCleared(_ boardID: String) -> Bool {
        progress.cleared.contains(boardID)
    }

    /// A weekly collection leaves one bookmark. Adding it twice is a no-op.
    func addBookmark(_ id: String) {
        guard !progress.bookmarks.contains(id) else { return }
        progress.bookmarks.append(id)
        save()
    }

    var bookmarkedIDs: Set<String> { Set(progress.bookmarks) }

    var bookmarks: [String] { progress.bookmarks }

    private func save() {
        guard let data = try? JSONEncoder().encode(progress) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
