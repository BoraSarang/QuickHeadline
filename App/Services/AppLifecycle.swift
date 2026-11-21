import AppKit
import ServiceManagement

/// 앱 수준 동작(Dock 노출·로그인 항목)을 한곳에서 다룬다.
/// 설정 화면과 앱 시작 경로가 같은 규칙을 쓰도록 여기에 모은다.
enum AppLifecycle {
    @MainActor
    static func applyDockVisibility(show: Bool) {
        let policy: NSApplication.ActivationPolicy = show ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }
        if !NSApp.setActivationPolicy(policy) {
            DebugLogger.warn(
                "APP",
                "Dock 아이콘 정책을 바꾸지 못했어요",
                code: "E-MACOS-APP-0703"
            )
            return
        }
        DebugLogger.info("APP", "Dock 아이콘 \(show ? "표시" : "숨김")")
    }

    /// `requiresApproval`은 사용자가 시스템 설정에서 승인해야 하는 상태다.
    /// 설정값은 켜진 것으로 유지해 사용자가 승인할 수 있게 한다.
    static var isLaunchAtLoginEnabled: Bool {
        switch SMAppService.mainApp.status {
        case .enabled, .requiresApproval:
            return true
        default:
            return false
        }
    }

    static var launchAtLoginNeedsApproval: Bool {
        SMAppService.mainApp.status == .requiresApproval
    }

    static func setLaunchAtLogin(_ enabled: Bool) throws {
        if enabled {
            switch SMAppService.mainApp.status {
            case .enabled, .requiresApproval:
                return
            default:
                try SMAppService.mainApp.register()
            }
        } else {
            switch SMAppService.mainApp.status {
            case .notRegistered, .notFound:
                return
            default:
                try SMAppService.mainApp.unregister()
            }
        }
    }
}
