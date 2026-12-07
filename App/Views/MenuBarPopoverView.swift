import SwiftUI
import AppKit
import QuickHeadlineCore

struct MenuBarPopoverView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    private var latest: Article? {
        model.articles.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            divider
            statusBlock
            if let latest {
                divider
                articlePreview(latest)
            }
            divider
            actions
            divider
            footer
        }
        .frame(width: 344)
        .background(QNColor.bg)
        .onAppear {
            // 메인 창이 처음부터 숨겨진 경우에도 여기서 openWindow를 확보한다.
            model.openWindowAction = openWindow
            // 설정한 주기가 지났으면 팝오버를 열 때 조용히 확인한다.
            Task { await model.maybeAutoCheckForUpdate() }
        }
    }

    private var divider: some View {
        Rectangle().fill(QNColor.line).frame(height: 1)
    }

    private var header: some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(QNColor.accent)
                Text("あ")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 27, height: 27)

            VStack(alignment: .leading, spacing: 0) {
                Text("QuickHeadline")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(QNColor.text)
                HStack(spacing: 4) {
                    Circle()
                        .fill(model.isPaused || model.isSnoozed ? QNColor.faint : QNColor.jade)
                        .frame(width: 4, height: 4)
                    Text(model.statusText)
                        .font(QNFont.caption(9.5))
                        .foregroundStyle(QNColor.muted)
                }
            }
            Spacer()
            Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0")")
                .font(QNFont.caption(9))
                .foregroundStyle(QNColor.faint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var statusBlock: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("다음 소식"))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.muted)
                Spacer()
                QNNextExposureText(
                    font: .system(size: 13, weight: .semibold),
                    color: QNColor.text
                )
            }
            Text(L("오늘 %d개 보여줬어요 · %d개 열어봤어요", model.todayExposureCount, model.todayClickedCount))
                .font(QNFont.caption(10))
                .foregroundStyle(QNColor.faint)
            if model.isSnoozed {
                Text(L("다시 시작하면 %d분 뒤부터 보여드려요", model.settings.intervalMinutes))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.gold)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func articlePreview(_ article: Article) -> some View {
        let display = model.settings.display(for: article.language)
        let showsMiddleLine: Bool = {
            switch article.language {
            case .japanese: return display.showPronunciation
            case .english: return display.showGlossary
            }
        }()
        return Button {
            model.open(article: article)
            NSApp.activate(ignoringOtherApps: true)
            closePopover()
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    QNPill(text: CategoryCatalog.label(article.category, language: article.language), color: QNColor.accent)
                    Text(article.author)
                        .font(QNFont.caption(9.5))
                        .foregroundStyle(QNColor.muted)
                        .lineLimit(1)
                    Text("·")
                        .foregroundStyle(QNColor.faint)
                    Text(L("%d분", article.readingMinutes))
                        .font(QNFont.caption(9.5))
                        .foregroundStyle(QNColor.faint)
                    Spacer()
                    if model.isUnread(article) {
                        Circle()
                            .fill(QNColor.accent)
                            .frame(width: 5, height: 5)
                    }
                }
                Text(article.title)
                    .font(QNFont.jp(16, weight: .semibold))
                    .foregroundStyle(QNColor.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if showsMiddleLine {
                    let middle = article.middleLineText
                    if !middle.isEmpty {
                        Text(middle)
                            .font(QNFont.pron(10.5))
                            .foregroundStyle(QNColor.jade)
                            .lineLimit(1)
                    }
                }
                if display.showMeaning {
                    Text(article.titleMeaning.isEmpty ? L("뜻 준비 중") : article.titleMeaning)
                        .font(QNFont.meaning(11))
                        .foregroundStyle(QNColor.textSoft)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("최근 글 %@", article.title))
    }

    private var actions: some View {
        VStack(spacing: 1) {
            menuRow(L("지금 하나 보기"), symbol: "sparkles", shortcut: "⇧⌘N") {
                model.scheduler.showNow(manual: true)
                closePopover()
            }
            if model.isPaused || model.isSnoozed {
                menuRow(L("다시 시작"), symbol: "play.fill", shortcut: "⇧⌘P") {
                    model.resume()
                }
            } else {
                menuRow(L("일시정지"), symbol: "pause.fill", shortcut: "⇧⌘P") {
                    model.pause()
                }
            }
            menuRow(L("30분 동안 쉬기"), symbol: "moon.zzz", shortcut: nil) {
                model.snooze(minutes: 30)
                closePopover()
            }
            Rectangle()
                .fill(QNColor.line)
                .frame(height: 1)
                .padding(.vertical, 3)
            menuRow(L("앱 열기"), symbol: "macwindow", shortcut: "⌘O") {
                model.activateMainWindow()
                closePopover()
            }
            menuRow(L("설정…"), symbol: "slider.horizontal.3", shortcut: "⌘,") {
                model.settingsPage = .general
                openSettings()
                closePopover()
            }
            menuRow(L("종료"), symbol: "power", shortcut: "⌘Q") {
                NSApp.terminate(nil)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
    }

    private func menuRow(
        _ title: String,
        symbol: String,
        shortcut: String?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(QNColor.muted)
                    .frame(width: 15)
                Text(title)
                    .font(QNFont.body(12))
                    .foregroundStyle(QNColor.text)
                Spacer()
                if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 10))
                        .foregroundStyle(QNColor.faint)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let update = model.availableUpdate {
                Button {
                    closePopover()
                    UpdateSheetPresenter.shared.show(update: update) {
                        model.openReleasePage(update)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 8.5))
                        Text(L("새 버전 %@ · 릴리스 노트 보기", update.version))
                            .font(QNFont.caption(9).weight(.semibold))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(QNColor.gold)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 3)
            }
            HStack(spacing: 4) {
                Image(systemName: "bell.slash")
                    .font(.system(size: 8))
                Text(L("알림 센터를 쓰지 않아요 · 새 글 배지 없음"))
                    .font(QNFont.caption(9))
            }
            Text(L("앱을 닫아도 메뉴바에서 조용히 계속돼요."))
                .font(QNFont.caption(9))
        }
        .foregroundStyle(QNColor.faint)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func closePopover() {
        dismiss()
    }
}

private struct MenuRowButtonStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                    .fill(configuration.isPressed ? QNColor.surface2 : (hovering ? QNColor.surface2.opacity(0.6) : Color.clear))
            )
            .onHover { hovering = $0 }
    }
}
