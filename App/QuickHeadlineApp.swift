import SwiftUI
import AppKit

@main
struct QuickHeadlineApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        WindowGroup("QuickHeadline", id: "main") {
            RootView()
                .environmentObject(model)
                .frame(minWidth: 1040, minHeight: 700)
        }
        .defaultSize(width: 1280, height: 800)
        .windowResizability(.contentMinSize)
        // 첫 실행(온보딩 전)과 사용자가 켠 경우에만 메인 창을 자동으로 연다.
        .defaultLaunchBehavior(
            model.settings.hasOnboarded && !model.settings.openMainWindowAtLaunch
                ? .suppressed
                : .presented
        )

        Window(L("한 판"), id: "game") {
            GameWindowView()
                .environmentObject(model)
        }
        .defaultSize(width: 980, height: 740)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        // 게임창은 앱을 다시 열었다고 복원하지 않는다. 도감에서 다시 고른다.
        .defaultLaunchBehavior(.suppressed)

        Settings {
            SettingsScreen()
                .environmentObject(model)
        }
        .defaultSize(width: 980, height: 780)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appSettings) {
                SettingsLink {
                    Text(L("설정…"))
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandMenu(L("소식")) {
                Button(L("지금 하나 보기")) {
                    model.scheduler.showNow(manual: true)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Button(model.isPaused ? L("다시 시작") : L("일시정지")) {
                    model.isPaused ? model.resume() : model.pause()
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Divider()

                Button(L("새 글 확인")) {
                    model.refreshNow()
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }

        MenuBarExtra {
            MenuBarPopoverView()
                .environmentObject(model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}

/// 메인 창이 숨겨진 채 시작해도 `openWindow`를 확보한다.
/// 메뉴 막대 라벨은 앱 시작 시 항상 그려지므로 여기서 잡아 둔다.
private struct MenuBarLabel: View {
    @ObservedObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image("MenuBarIcon")
            .renderingMode(.template)
            .accessibilityLabel("QuickHeadline")
            .onAppear { model.openWindowAction = openWindow }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let settings = AppModel.shared.settings
        AppLifecycle.applyDockVisibility(show: settings.showInDock)
        // 첫 실행 온보딩이나 "시작 시 메인 창" 설정이 켜져 있으면 창을 앞으로.
        if !settings.hasOnboarded || settings.openMainWindowAtLaunch {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows
                    .first(where: { $0.title == "QuickHeadline" })?
                    .makeKeyAndOrderFront(nil)
            }
        }
        DebugLogger.info("APP", "applicationDidFinishLaunching")
        // 설정한 주기에 맞춰 조용히 새 버전을 확인한다. 네트워크가 없으면 상태만 남긴다.
        Task { await AppModel.shared.maybeAutoCheckForUpdate() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            AppModel.shared.activateMainWindow()
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        AppModel.shared.saveNow()
        TranslationUsageStore.shared.flush()
        AppModel.shared.scheduler.stop()
        AppModel.shared.speech.stop()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }
}
