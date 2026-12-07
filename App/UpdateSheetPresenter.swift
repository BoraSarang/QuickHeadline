import AppKit
import SwiftUI
import QuickHeadlineCore

/// 메뉴바 팝오버는 별도 `NSPopover`라 시트를 붙일 창이 없다.
/// 앱 수명과 함께하는 전용 `NSWindow`에 릴리스 노트를 담아 띄운다.
@MainActor
final class UpdateSheetPresenter {
    static let shared = UpdateSheetPresenter()

    private var window: NSWindow?

    private init() {}

    func show(update: AvailableUpdate, onOpenRelease: @escaping () -> Void) {
        window?.close()

        let sheet = UpdateNotesSheet(
            update: update,
            onOpenRelease: onOpenRelease,
            onClose: { [weak self] in self?.window?.close() }
        )
        let hosting = NSHostingController(rootView: sheet)
        let window = NSWindow(contentViewController: hosting)
        window.title = L("업데이트")
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }
}
