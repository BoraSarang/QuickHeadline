import SwiftUI
import QuickHeadlineCore

/// The "한 판" lobby. It appears in the sidebar once the reader has actually
/// read something, and works in both languages: Japanese leads with kana
/// games, English with words and sentences.
struct GamesView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow
    @State private var showingOtherGames = false
    @AppStorage("games.lastPlayed") private var lastPlayedGameRaw = ""

    var body: some View {
        let content = model.gameContent
        let recommended = content.recommendedMode(
            lastPlayed: GameMode(rawValue: lastPlayedGameRaw)
        )

        return VStack(spacing: 0) {
            header(content: content)
            divider
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let recommended {
                        recommendedCard(recommended, content: content)
                        if content.availableModes.count > 1 {
                            otherGames(content: content, recommended: recommended)
                        }
                    } else {
                        emptyState
                    }
                    footnote
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 36)
            }
        }
        .background(QNColor.bg)
    }

    // MARK: - Header

    private func header(content: GameContent) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("한 판"))
                        .font(QNFont.display(26))
                        .foregroundStyle(QNColor.text)
                    Text(L("읽은 것과 누른 것만으로 조용히 놀아요."))
                        .font(QNFont.caption(11.5))
                        .foregroundStyle(QNColor.muted)
                }
                Spacer()
                Text(materialSummary(content: content))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    private func materialSummary(content: GameContent) -> String {
        let words = content.wordPairs.count
        let read = model.openedArticleIDs.count
        if model.settings.selectedLanguage.usesCharacterCoverage {
            return L(
                "만난 글자 %d자 · 누른 단어 %d개 · 읽은 글 %d편",
                model.knownCharacterCount,
                words,
                read
            )
        }
        return L("누른 단어 %d개 · 읽은 글 %d편", words, read)
    }

    private var divider: some View {
        Rectangle().fill(QNColor.line).frame(height: 1)
    }

    // MARK: - Recommended

    private func recommendedCard(_ mode: GameMode, content: GameContent) -> some View {
        QNCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L("오늘의 한 판"))
                        .font(QNFont.caption(10.5).weight(.semibold))
                        .foregroundStyle(QNColor.accent)
                        .textCase(.uppercase)
                        .tracking(0.7)
                    Text(gameMeta(mode, content: content))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                    Spacer()
                }

                Text(gameInvitation(mode, content: content))
                    .font(QNFont.title(18))
                    .foregroundStyle(QNColor.text)
                    .fixedSize(horizontal: false, vertical: true)

                Text(gameDetail(mode))
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNColor.muted)

                HStack {
                    Spacer()
                    Button(L("놀기")) { start(mode, content: content) }
                        .buttonStyle(QNPrimaryButtonStyle())
                }
            }
        }
    }

    // MARK: - Other games

    private func otherGames(content: GameContent, recommended: GameMode) -> some View {
        let others = GameMode.allCases.filter { $0 != recommended }
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeOut(duration: 0.16)) { showingOtherGames.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Text(L("다른 놀이"))
                        .font(QNFont.caption(10.5).weight(.medium))
                        .foregroundStyle(QNColor.muted)
                    Spacer()
                    Image(systemName: showingOtherGames ? "chevron.up" : "chevron.down")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(QNColor.faint)
                }
                .padding(.top, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showingOtherGames {
                VStack(spacing: 6) {
                    ForEach(others) { mode in
                        otherGameRow(mode, content: content)
                    }
                }
                .padding(.top, 8)
            }
        }
    }

    private func otherGameRow(_ mode: GameMode, content: GameContent) -> some View {
        let availability = content.availability(for: mode)
        return HStack(spacing: 10) {
            Image(systemName: mode.playSymbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(availability.isAvailable ? QNColor.jade : QNColor.faint)
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(availability.isAvailable ? QNColor.jadeSoft : QNColor.surface2)
                )
            VStack(alignment: .leading, spacing: 1) {
                Text(mode.playTitle)
                    .font(QNFont.body(12.5).weight(.medium))
                    .foregroundStyle(availability.isAvailable ? QNColor.text : QNColor.muted)
                Text(availability.isAvailable ? gameMeta(mode, content: content) : gameRequirement(mode))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }
            Spacer()
            if availability.isAvailable {
                Button(L("놀기")) { start(mode, content: content) }
                    .buttonStyle(QNSecondaryButtonStyle())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.5))
        )
    }

    // MARK: - Empty

    private var emptyState: some View {
        QNCard(padding: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("아직 놀 재료가 부족해요."))
                    .font(QNFont.title(16))
                    .foregroundStyle(QNColor.text)
                Text(L("글을 읽거나 궁금한 단어를 누르면 여기에 놀이가 생겨요."))
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var footnote: some View {
        Text(L("이미 만난 것만 재료로 써요. 점수와 타이머는 없어요."))
            .font(QNFont.caption(10.5))
            .foregroundStyle(QNColor.faint)
            .padding(.top, 2)
    }

    // MARK: - Copy

    private func gameMeta(_ mode: GameMode, content: GameContent) -> String {
        let availability = content.availability(for: mode)
        switch mode {
        case .kanaMatch:
            return L("가나 짝 · %d쌍", availability.pairCount)
        case .wordMatch:
            let language = availability.language ?? content.preferredLanguage
            return L("%@ 단어 %d쌍", language == .japanese ? L("일본어") : L("영어"), availability.pairCount)
        case .sentenceScramble:
            return L("문장 조각 · %d문장", availability.materialCount)
        case .kanaPath:
            return L("글자 길 · %d자", availability.materialCount)
        case .hiddenFind:
            return L("숨은 글자 · %d글", availability.materialCount)
        case .sentenceWorkshop:
            return L("문장 공작소 · %d문장", availability.materialCount)
        case .wordChain:
            return L("단어 사슬 · %d단어", availability.materialCount)
        case .kanaListen:
            return L("소리 글자 · %d자", availability.materialCount)
        }
    }

    private func gameInvitation(_ mode: GameMode, content: GameContent) -> String {
        switch mode {
        case .kanaMatch:
            return L("만난 글자 %d자로 짝을 맞춰 볼까요?", content.kanaPairs.count)
        case .wordMatch:
            let language = content.wordLanguage() ?? content.preferredLanguage
            return L("내가 눌렀던 %@ 단어로 짝을 맞춰 볼까요?", language == .japanese ? L("일본어") : L("영어"))
        case .sentenceScramble:
            return L("읽던 문장을 다시 조각해 볼까요?")
        case .kanaPath:
            return L("만난 글자 %d자로 소리 길을 이어 볼까요?", content.kanaPathKana.count)
        case .hiddenFind:
            return L("읽던 글 속에서 숨은 글자를 찾아볼까요?")
        case .sentenceWorkshop:
            return L("읽던 문장을 새로 조립해 볼까요?")
        case .wordChain:
            return L("눌렀던 단어로 사슬을 이어 볼까요?")
        case .kanaListen:
            return L("읽어 주는 글자를 듣고 맞춰 볼까요?")
        }
    }

    private func gameDetail(_ mode: GameMode) -> String {
        switch mode {
        case .kanaMatch: return L("이미 만난 글자만 나와요.")
        case .wordMatch: return L("궁금해서 누른 단어만 나와요.")
        case .sentenceScramble: return L("읽은 글의 문장만 나와요.")
        case .kanaPath: return L("모음이나 자음이 같은 글자끼리 이어져요.")
        case .hiddenFind: return L("읽은 글의 본문만 나와요.")
        case .sentenceWorkshop: return L("순서가 여러 가지여도 괜찮아요.")
        case .wordChain: return L("끝 글자로 시작하는 단어만 이어져요.")
        case .kanaListen: return L("만난 가나를 소리로 들려줘요.")
        }
    }

    private func gameRequirement(_ mode: GameMode) -> String {
        switch mode {
        case .kanaMatch: return L("가나를 3자 이상 만나면 열려요.")
        case .wordMatch: return L("궁금한 단어를 3개 이상 누르면 열려요.")
        case .sentenceScramble: return L("글을 하나 읽으면 열려요.")
        case .kanaPath: return L("가나를 8자 이상 만나면 열려요.")
        case .hiddenFind: return L("글을 하나 읽으면 열려요.")
        case .sentenceWorkshop: return L("글을 하나 읽으면 열려요.")
        case .wordChain: return L("단어를 5개 이상 누르고 사슬이 이어지면 열려요.")
        case .kanaListen: return L("가나를 6자 이상 만나면 열려요.")
        }
    }

    private func start(_ mode: GameMode, content: GameContent) {
        lastPlayedGameRaw = mode.rawValue
        model.activeGame = CollectionGame(mode: mode, content: content)
        openWindow(id: "game")
    }
}
