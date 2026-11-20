import Foundation
import AppKit
import Intents

enum SystemState {
    static var isLowPowerMode: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    static var isScreenLocked: Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        return (session["CGSSessionScreenIsLocked"] as? Bool) ?? false
    }

    /// A layer-0 window that covers a whole screen is almost always a full-screen app.
    static var isFullscreenAppVisible: Bool {
        guard let windows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return false }

        // CGWindow coordinates start at the top-left of the main display,
        // while NSScreen frames start at the bottom-left. Convert before comparing.
        let mainMaxY = NSScreen.screens.first?.frame.maxY ?? 0
        let screens = NSScreen.screens.map { screen in
            CGRect(
                x: screen.frame.minX,
                y: mainMaxY - screen.frame.maxY,
                width: screen.frame.width,
                height: screen.frame.height
            )
        }
        for window in windows {
            guard let layer = window[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let owner = window[kCGWindowOwnerName as String] as? String else { continue }
            if owner == "QuickHeadline" { continue }
            if owner == "Window Server" || owner == "Dock" || owner == "Finder" { continue }
            guard let boundsDict = window[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            for screen in screens {
                if abs(bounds.minX - screen.minX) < 3,
                   abs(bounds.minY - screen.minY) < 3,
                   abs(bounds.width - screen.width) < 3,
                   abs(bounds.height - screen.height) < 3 {
                    return true
                }
            }
        }
        return false
    }
}

@MainActor
final class FocusMonitor: ObservableObject {
    @Published private(set) var isFocused = false
    @Published private(set) var authorization: INFocusStatusAuthorizationStatus = .notDetermined

    private var pollTask: Task<Void, Never>?

    func startPolling() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.refresh()
                try? await Task.sleep(nanoseconds: 20_000_000_000)
            }
        }
    }

    func refresh() {
        let center = INFocusStatusCenter.default
        authorization = center.authorizationStatus
        if authorization == .authorized {
            isFocused = center.focusStatus.isFocused ?? false
        } else {
            isFocused = false
        }
    }

    func requestAccessIfNeeded() async {
        let center = INFocusStatusCenter.default
        authorization = center.authorizationStatus
        if authorization == .notDetermined {
            let status = await center.requestAuthorization()
            authorization = status
            if status != .authorized {
                DebugLogger.warn("FOCUS", "집중 모드 권한을 사용할 수 없어요", code: "E-MACOS-EXP-0402")
            }
        }
        refresh()
    }
}
