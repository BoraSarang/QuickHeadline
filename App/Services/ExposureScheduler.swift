import Foundation
import SwiftUI
import AppKit
import QuickHeadlineCore

@MainActor
final class ExposureScheduler: ObservableObject {
    private unowned let model: AppModel
    @Published private(set) var nextFireAt: Date?
    @Published private(set) var isShowing = false

    private var timer: Timer?
    private var currentExposureID: UUID?
    private var lastShownAt: Date?
    private var nextPrefetchTask: Task<Void, Never>?
    private let defaultsKey = "qh.nextExposureAt"

    init(model: AppModel) {
        self.model = model
    }

    deinit {
        timer?.invalidate()
    }

    var secondsUntilNext: TimeInterval {
        guard let nextFireAt else { return 0 }
        return max(0, nextFireAt.timeIntervalSinceNow)
    }

    func start() {
        var stored = UserDefaults.standard.object(forKey: defaultsKey) as? Double
        if stored == nil,
           let legacy = LegacyDefaults.suite()?.object(forKey: LegacyDefaults.nextExposureKey) as? Double {
            stored = legacy
            UserDefaults.standard.set(legacy, forKey: defaultsKey)
        }
        if let stored {
            nextFireAt = Date(timeIntervalSince1970: stored)
        } else if model.settings.hasOnboarded {
            nextFireAt = Date().addingTimeInterval(model.settings.interval)
        }

        // A due timestamp from a previous launch should fire after the UI settles.
        if let next = nextFireAt, next <= Date() {
            nextFireAt = Date().addingTimeInterval(4)
        }

        timer?.invalidate()
        let ticker = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(ticker, forMode: .common)
        timer = ticker
        persist()
        DebugLogger.info("EXPOSURE", "스케줄러 시작 · 다음 \(nextFireAt.map { QNFormat.minutes($0.timeIntervalSinceNow) } ?? "없음")")
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func resetAfterOnboarding() {
        lastShownAt = nil
        nextFireAt = Date().addingTimeInterval(model.settings.interval)
        persist()
    }

    func settingsChanged() {
        guard model.settings.hasOnboarded else { return }
        if nextFireAt == nil {
            nextFireAt = Date().addingTimeInterval(model.settings.interval)
        }
        persist()
    }

    func didPauseOrResume() {
        if model.settings.isPaused() {
            nextFireAt = nil
        } else {
            nextFireAt = Date().addingTimeInterval(model.settings.interval)
        }
        persist()
    }

    func dismissCurrent() {
        FloatingPanelController.shared.dismiss(clicked: false)
    }

    // MARK: - Tick

    private func tick() {
        guard model.settings.hasOnboarded else { return }
        guard !isShowing else { return }
        guard !model.settings.isPaused() else {
            if nextFireAt != nil {
                nextFireAt = nil
                persist()
            }
            return
        }
        guard let next = nextFireAt else {
            nextFireAt = Date().addingTimeInterval(model.settings.interval)
            persist()
            return
        }
        guard Date() >= next else { return }

        if model.settings.isQuiet(at: Date()) {
            nextFireAt = nextQuietEnd(after: Date())
            persist()
            return
        }

        let blocked = (model.settings.skipFullscreen && SystemState.isFullscreenAppVisible)
            || (model.settings.skipLowPower && SystemState.isLowPowerMode)
            || (model.settings.focusAware && model.focusMonitor.isFocused)
            || SystemState.isScreenLocked

        if blocked {
            nextFireAt = Date().addingTimeInterval(5 * 60)
            persist()
            return
        }

        showNow(manual: false)
    }

    func showNow(manual: Bool) {
        guard !isShowing else { return }
        guard model.settings.hasOnboarded else { return }
        if model.settings.isPaused() {
            if manual {
                model.showToast(L("일시정지 중이에요"), detail: L("다시 시작하면 보여드릴게요."))
            }
            nextFireAt = nil
            persist()
            return
        }

        guard let article = model.nextArticleForExposure() else {
            if manual {
                model.showToast(L("아직 새 글이 없어요"), detail: L("수집이 끝나면 조용히 알려드릴게요."))
            }
            nextFireAt = Date().addingTimeInterval(10 * 60)
            persist()
            return
        }

        let exposureID = model.recordFloatingShown(article: article)
        currentExposureID = exposureID
        lastShownAt = Date()
        isShowing = true
        nextFireAt = Date().addingTimeInterval(model.settings.interval)
        persist()

        model.prefetchSpeech(for: [article], limit: 1, language: article.language)

        FloatingPanelController.shared.show(
            article: article,
            exposureID: exposureID,
            settings: model.settings,
            onOpen: { [weak self] article, exposure in
                guard let self else { return }
                self.model.recordFloatingClicked(exposureID: exposure)
                self.model.open(articleID: article.id)
                self.isShowing = false
                self.currentExposureID = nil
            },
            onDismiss: { [weak self] exposure, clicked in
                guard let self else { return }
                self.model.recordFloatingDismissed(exposureID: exposure, clicked: clicked)
                self.isShowing = false
                self.currentExposureID = nil
            },
            onReplay: { [weak self] article in
                self?.model.replayFloatingTitle(article)
            }
        )

        if model.settings.autoSpeak {
            model.autoReadFloatingTitle(article)
            prefetchNextFloating()
        }
    }

    /// 다음 카드의 제목을 미리 합성해 둔다. Edge 합성이 느릴 때도
    /// 카드가 뜨는 순간 바로 읽을 수 있게 하는 것이 목적이다.
    private func prefetchNextFloating(delay: TimeInterval = 20) {
        nextPrefetchTask?.cancel()
        nextPrefetchTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            guard self.model.settings.autoSpeak, !self.model.settings.isPaused() else { return }
            guard let next = self.model.nextArticleForExposure() else { return }
            self.model.prefetchSpeech(for: [next], limit: 1, language: next.language)
            DebugLogger.info(
                "SPEECH",
                "다음 플로팅 미리 합성 · \(next.language.rawValue) · \(next.noteKey)"
            )
        }
    }

    // MARK: - Helpers

    private func nextQuietEnd(after date: Date) -> Date {
        var calendar = Calendar.current
        calendar.timeZone = .current
        let endHour = model.settings.quietEndHour
        let startOfDay = calendar.startOfDay(for: date)
        var candidate = calendar.date(byAdding: .hour, value: endHour, to: startOfDay) ?? date
        if candidate <= date {
            candidate = calendar.date(byAdding: .day, value: 1, to: candidate) ?? date.addingTimeInterval(3600)
        }
        // At least a minute so the timer does not spin at the boundary.
        return candidate.addingTimeInterval(60)
    }

    private func persist() {
        if let nextFireAt {
            UserDefaults.standard.set(nextFireAt.timeIntervalSince1970, forKey: defaultsKey)
        } else {
            UserDefaults.standard.removeObject(forKey: defaultsKey)
        }
    }
}
