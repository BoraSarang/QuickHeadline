import SwiftUI
import AppKit
import QuartzCore
import QuickHeadlineCore

@MainActor
final class FloatingPanelController {
    static let shared = FloatingPanelController()

    private var panel: NSPanel?
    private var article: Article?
    private var exposureID: UUID?
    private var onOpen: ((Article, UUID) -> Void)?
    private var onDismiss: ((UUID, Bool) -> Void)?
    private var onReplay: ((Article) -> Void)?
    private var isDismissing = false

    private let cardWidth: CGFloat = 438
    private let shadowPadding: CGFloat = 22

    func show(
        article: Article,
        exposureID: UUID,
        settings: AppSettings,
        onOpen: @escaping (Article, UUID) -> Void,
        onDismiss: @escaping (UUID, Bool) -> Void,
        onReplay: @escaping (Article) -> Void
    ) {
        closeImmediately()

        self.article = article
        self.exposureID = exposureID
        self.onOpen = onOpen
        self.onDismiss = onDismiss
        self.onReplay = onReplay
        self.isDismissing = false

        let card = FloatingCardView(
            article: article,
            settings: settings,
            onClose: { [weak self] in self?.dismiss(clicked: false) },
            onOpen: { [weak self] in self?.openFromCard() },
            onReplay: { [weak self] in
                guard let self, let article = self.article else { return }
                self.onReplay?(article)
            }
        )
        .frame(width: cardWidth)

        let panelWidth = cardWidth + shadowPadding * 2
        let host = NSHostingView(rootView: card.padding(shadowPadding))
        // [HARD] SwiftUI가 창 크기(contentMin/Max·preferredSize)를 직접 관리하면
        // 패널 프레임 애니메이션과 updateAnimatedWindowSize가 서로 재진입해
        // AppKit 제약 업데이트 패스가 한도를 넘고 앱이 죽는다(qn-bj5).
        // 카드 크기는 아래에서 우리가 정하고, SwiftUI에는 창 크기를 맡기지 않는다.
        host.sizingOptions = []
        host.translatesAutoresizingMaskIntoConstraints = true
        host.frame = NSRect(x: 0, y: 0, width: panelWidth, height: 340)
        host.layoutSubtreeIfNeeded()

        // 카드가 실제로 필요로 하는 높이를 그대로 쓴다. 예전 420 상한은 긴 제목·발음·뜻이
        // 겹치면 하단 행을 잘라냈고, 호버 때 높이를 다시 재지 않아 더 심해졌다.
        // 이제 호버 안내는 기존 행 안에서만 바뀌므로 표시 중 높이가 고정된다.
        let ideal = host.fittingSize
        let screenLimit = (NSScreen.main?.visibleFrame.height ?? 900) - 80
        let maxPanelHeight = min(560, screenLimit)
        let contentHeight = ideal.height >= 220 ? ideal.height : 300
        let panelHeight = min(maxPanelHeight, max(300, contentHeight))
        host.frame = NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight)

        // NSHostingView를 창의 contentView로 바로 쓰지 않고 컨테이너에 담는다.
        // contentView 교체·오토리사이즈가 창 제약 갱신과 얽히지 않게 하는 안전장치.
        let container = NSView(frame: NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight))
        container.autoresizesSubviews = true
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.acceptsMouseMovedEvents = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.contentView = container
        // 창 크기를 고정해 SwiftUI/AppKit이 서로 크기를 바꾸려는 여지를 없앤다(qn-bj5).
        panel.contentMinSize = NSSize(width: panelWidth, height: panelHeight)
        panel.contentMaxSize = NSSize(width: panelWidth, height: panelHeight)

        let finalFrame = targetFrame(
            width: panelWidth,
            height: panelHeight,
            corner: settings.floatingCorner
        )
        panel.setFrame(finalFrame, display: true)
        self.panel = panel

        let reduceMotion = settings.reduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion {
            panel.alphaValue = 0
            panel.setFrame(finalFrame, display: true)
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                panel.animator().alphaValue = 1
            }
        } else {
            panel.alphaValue = 0
            panel.setFrame(
                NSRect(x: finalFrame.origin.x + 26, y: finalFrame.origin.y, width: panelWidth, height: panelHeight),
                display: true
            )
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.52
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                panel.animator().alphaValue = 1
                panel.animator().setFrame(finalFrame, display: true)
            }
        }
        DebugLogger.info("EXPOSURE", "플로팅 패널 표시 · \(article.noteKey) · \(Int(panelWidth))x\(Int(panelHeight))")
    }

    func dismiss(clicked: Bool) {
        guard let panel, !isDismissing else { return }
        isDismissing = true
        let exposure = exposureID
        let dismissHandler = onDismiss
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let frame = panel.frame

        let finish = { [weak self] in
            panel.orderOut(nil)
            self?.panel = nil
            self?.article = nil
            self?.exposureID = nil
            self?.onOpen = nil
            self?.onDismiss = nil
            self?.onReplay = nil
            self?.isDismissing = false
            if !clicked, let exposure {
                dismissHandler?(exposure, false)
            }
        }

        if reduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                panel.animator().alphaValue = 0
            } completionHandler: {
                finish()
            }
        } else {
            let outFrame = NSRect(
                x: frame.origin.x + 20,
                y: frame.origin.y,
                width: frame.width,
                height: frame.height
            )
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.32
                context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().alphaValue = 0
                panel.animator().setFrame(outFrame, display: true)
            } completionHandler: {
                finish()
            }
        }
    }

    private func openFromCard() {
        guard let article, let exposureID, let onOpen else { return }
        onOpen(article, exposureID)
        self.onOpen = nil
        dismiss(clicked: true)
    }

    private func closeImmediately() {
        onOpen = nil
        onDismiss = nil
        onReplay = nil
        isDismissing = false
        panel?.orderOut(nil)
        panel = nil
    }

    private func targetFrame(width: CGFloat, height: CGFloat, corner: String) -> NSRect {
        let screen = NSScreen.screens.first {
            NSMouseInRect(NSEvent.mouseLocation, $0.frame, false)
        } ?? NSScreen.main ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        let x: CGFloat
        let y: CGFloat
        switch corner {
        case "topLeft":
            x = visible.minX + 18
            y = visible.maxY - height - 42
        case "bottomRight":
            x = visible.maxX - width - 18
            y = visible.minY + 20
        case "bottomLeft":
            x = visible.minX + 18
            y = visible.minY + 20
        default:
            x = visible.maxX - width - 18
            y = visible.maxY - height - 42
        }
        return NSRect(x: x, y: y, width: width, height: height)
    }
}
