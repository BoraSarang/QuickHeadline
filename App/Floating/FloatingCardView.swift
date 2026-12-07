import SwiftUI
import Combine
import AVFoundation
import QuickHeadlineCore

struct FloatingCardView: View {
    let article: Article
    let settings: AppSettings
    var onClose: () -> Void
    var onOpen: () -> Void
    var onReplay: () -> Void

    @State private var remaining: Double
    @State private var hovering = false
    @ObservedObject private var speech = AppModel.shared.speech

    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    init(
        article: Article,
        settings: AppSettings,
        onClose: @escaping () -> Void,
        onOpen: @escaping () -> Void,
        onReplay: @escaping () -> Void
    ) {
        self.article = article
        self.settings = settings
        self.onClose = onClose
        self.onOpen = onOpen
        self.onReplay = onReplay
        _remaining = State(initialValue: Double(settings.holdSeconds))
    }

    private var hold: Double { Double(max(4, settings.holdSeconds)) }
    private var progress: Double { max(0, min(1, remaining / hold)) }
    private var secondsLeft: Int { max(0, Int(ceil(remaining))) }
    private var pronunciation: String { article.middleLineText }
    private var meaningPending: Bool { article.titleMeaning.isEmpty }
    private var display: LanguageDisplay { settings.display(for: article.language) }
    private var showsMiddleLine: Bool {
        switch article.language {
        case .japanese: return display.showPronunciation
        case .english: return display.showGlossary
        }
    }

    /// 이 카드의 제목을 읽는 중이면 현재 단어 범위.
    private var titleSpokenRange: NSRange? {
        guard speech.isSpeaking, speech.currentTitleArticleID == article.id else { return nil }
        return speech.currentSpokenRange
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.bottom, 12)

            ThreeLineTitle(
                japanese: article.title,
                pronunciation: pronunciation,
                meaning: article.titleMeaning,
                jpSize: 25,
                pronSize: 13,
                meaningSize: 13.5,
                spacing: 4,
                showFurigana: article.language == .japanese && display.showFurigana,
                meaningPending: meaningPending,
                showPronunciation: showsMiddleLine,
                showMeaning: display.showMeaning,
                maxTitleLines: 3,
                maxPronunciationLines: 2,
                maxMeaningLines: 2,
                spokenRange: titleSpokenRange
            )

            Spacer(minLength: 10)

            metaRow

            // 호버 안내는 높이를 늘리지 않도록 아래 행의 남은 시간 자리에만 표시한다.
            // (패널 높이는 표시 시점에 고정되므로 새 행을 넣으면 잘린다.)
            bottomRow
                .padding(.top, 10)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .frame(width: 438, alignment: .leading)
        .background(
            ZStack {
                VisualEffectView(material: .popover, blending: .behindWindow)
                QNColor.surface.opacity(0.70)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(alignment: .bottom) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    QNColor.surface3.opacity(0.6)
                    LinearGradient(
                        colors: [QNColor.accent, Color(red: 1.0, green: 0.54, blue: 0.43)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: proxy.size.width * progress)
                }
            }
            .frame(height: 4)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(QNColor.line.opacity(0.55), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 34, x: 0, y: 18)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture { onOpen() }
        .onHover { value in
            withAnimation(.easeOut(duration: 0.15)) { hovering = value }
        }
        .onReceive(ticker) { _ in
            guard !hovering else { return }
            remaining -= 0.1
            if remaining <= 0 {
                remaining = 0
                onClose()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("새 글 %@", article.title))
    }

    private var header: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(QNColor.accent)
                .frame(width: 6, height: 6)
            Text(L("새 글"))
                .font(QNFont.caption(11).weight(.semibold))
                .foregroundStyle(QNColor.accent)
            Text("·")
                .font(QNFont.caption(11))
                .foregroundStyle(QNColor.faint)
            Text(CategoryCatalog.label(article.category, language: article.language))
                .font(QNFont.caption(11).weight(.medium))
                .foregroundStyle(QNColor.muted)
            Spacer()
            Text(L("방금"))
                .font(QNFont.caption(11))
                .foregroundStyle(QNColor.faint)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(QNColor.muted)
                    .frame(width: 22, height: 22)
                    .background(
                        Circle().fill(QNColor.surface2.opacity(0.9))
                    )
            }
            .buttonStyle(.plain)
            .help(L("닫기"))
            .accessibilityLabel(L("닫기"))
        }
    }

    private var metaRow: some View {
        HStack(spacing: 8) {
            Text(article.author)
                .font(QNFont.caption(12))
                .foregroundStyle(QNColor.muted)
                .lineLimit(1)
            Text("·")
                .foregroundStyle(QNColor.faint)
            Text(L("%d분", article.readingMinutes))
                .font(QNFont.caption(12))
                .foregroundStyle(QNColor.muted)
            QNPill(text: CategoryCatalog.label(article.category, language: article.language))
            Spacer()
            Button(action: onOpen) {
                HStack(spacing: 4) {
                    Text(L("열기"))
                    Text("↵")
                        .foregroundStyle(QNColor.accentInk.opacity(0.7))
                }
                .font(QNFont.body(12).weight(.semibold))
                .foregroundStyle(QNColor.accentInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous).fill(QNColor.accent)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("글 열기"))
        }
    }

    private var bottomRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(settings.autoSpeak ? QNColor.accent : QNColor.faint)
            Text(
                settings.autoSpeak
                    ? L("자동 읽기 · %.1f× · %@", displayRate, voiceName)
                    : L("자동 읽기 꺼짐")
            )
            .font(QNFont.caption(11))
            .foregroundStyle(QNColor.muted)
            .lineLimit(1)
            Spacer(minLength: 6)

            Button {
                remaining = hold
                onReplay()
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 9, weight: .semibold))
                    Text(L("다시 읽기"))
                        .font(QNFont.caption(10.5).weight(.medium))
                }
                .foregroundStyle(QNColor.textSoft)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(QNColor.surface2))
            }
            .buttonStyle(.plain)
            .help(L("처음부터 다시 읽어요"))
            .accessibilityLabel(L("다시 읽기"))

            Group {
                if hovering {
                    Text(L("일시정지"))
                        .foregroundStyle(QNColor.accent)
                } else {
                    Text(L("%d초 남음", secondsLeft))
                        .foregroundStyle(QNColor.muted)
                        .monospacedDigit()
                }
            }
            .font(QNFont.caption(11).weight(.medium))
            .lineLimit(1)
            .frame(minWidth: 54, alignment: .trailing)
        }
    }

    private var usesEdge: Bool {
        settings.ttsEngine != .apple && EdgeTTS.isInstalled
    }

    private var displayRate: Double {
        usesEdge ? settings.edgeRate : settings.speechRate
    }

    private var voiceName: String {
        if usesEdge {
            let id = article.language == .japanese ? settings.edgeJapaneseVoice : settings.edgeEnglishVoice
            return EdgeTTS.voices.first(where: { $0.id == id })?.name ?? L("Edge 음성")
        }
        if let id = settings.voiceIdentifier(for: article.language),
           let voice = AVSpeechSynthesisVoice(identifier: id) {
            return voice.name.replacingOccurrences(of: " (Enhanced)", with: "")
        }
        let needle = article.language == .japanese ? "kyoko" : "samantha"
        return AVSpeechSynthesisVoice.speechVoices().first(where: {
            $0.name.localizedCaseInsensitiveContains(needle)
        })?.name ?? L("시스템 음성")
    }
}
