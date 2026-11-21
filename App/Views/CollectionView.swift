import SwiftUI
import QuickHeadlineCore

struct CollectionView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow

    enum Tab: String, CaseIterable, Identifiable {
        case kana, kanji, words, stats

        var id: String { rawValue }

        var title: String {
            switch self {
            case .kana: return L("가나")
            case .kanji: return L("한자")
            case .words: return L("단어장")
            case .stats: return L("기록")
            }
        }

        var symbol: String {
            switch self {
            case .kana: return "character.textbox"
            case .kanji: return "character.book.closed"
            case .words: return "bookmark"
            case .stats: return "chart.bar"
            }
        }
    }

    @State private var tab: Tab = .kana
    @State private var showingKatakana = false
    @State private var showingOtherGames = false
    @AppStorage("games.lastPlayed") private var lastPlayedGameRaw = ""

    private var overall: (percent: Double, collected: Int, known: Int) {
        model.overall()
    }

    var body: some View {
        collectionBody
    }

    private var collectionBody: some View {
        VStack(spacing: 0) {
            header
            divider
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    statsRow
                    if model.canSeeGames {
                        gameCard
                    }
                    tabBar
                    switch tab {
                    case .kana: kanaSection
                    case .kanji: kanjiSection
                    case .words: wordsSection
                    case .stats: metricsSection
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

    private var divider: some View {
        Rectangle().fill(QNColor.line).frame(height: 1)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L("글자 도감"))
                    .font(QNFont.display(26))
                    .foregroundStyle(QNColor.text)
                Text(L("외우지 않아도 돼요. 만난 글자가 하나씩 쌓여요."))
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNColor.muted)
            }
            Spacer()
            Button {
                model.section = .feed
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 9, weight: .semibold))
                    Text(L("피드로 돌아가기"))
                }
            }
            .buttonStyle(QNSecondaryButtonStyle())
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: 10) {
            statCard(
                value: "\(model.todayStats.sentencesRead)",
                label: L("오늘 읽은 문장"),
                note: L("스트릭 없음"),
                tint: QNColor.accent
            )
            statCard(
                value: "\(model.knownCharacterCount)",
                label: L("모은 글자"),
                note: L("가나 + 한자"),
                tint: QNColor.jade
            )
            statCard(
                value: "\(model.knownHiraganaCount) / 46",
                label: L("히라가나"),
                note: L("만남"),
                tint: QNColor.gold
            )
            statCard(
                value: model.topCategory == "—" ? "—" : CategoryCatalog.label(model.topCategory),
                label: L("최다 카테고리"),
                note: L("%d편", model.categoryCounts.values.max() ?? 0),
                tint: QNColor.muted
            )
        }
    }

    private func statCard(value: String, label: String, note: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(QNFont.caption(10.5))
                .foregroundStyle(QNColor.muted)
            Text(value)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(QNColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            HStack(spacing: 4) {
                Circle()
                    .fill(tint)
                    .frame(width: 4, height: 4)
                Text(note)
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .fill(QNColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .strokeBorder(QNColor.line, lineWidth: 1)
        )
    }

    // MARK: - Games

    private var gameCard: some View {
        let content = model.gameContent
        let lastPlayed = GameMode(rawValue: lastPlayedGameRaw)
        let recommended = content.recommendedMode(lastPlayed: lastPlayed)

        return QNCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L("한 판"))
                        .font(QNFont.caption(10.5).weight(.semibold))
                        .foregroundStyle(QNColor.accent)
                        .textCase(.uppercase)
                        .tracking(0.7)
                    if let recommended {
                        Text(gameMeta(recommended, content: content))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.faint)
                    }
                    Spacer()
                }

                if let recommended {
                    Text(gameInvitation(recommended, content: content))
                        .font(QNFont.title(16))
                        .foregroundStyle(QNColor.text)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(alignment: .center, spacing: 10) {
                        Text(gameDetail(recommended))
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNColor.muted)
                        Spacer()
                        Button(L("놀기")) { start(recommended, content: content) }
                            .buttonStyle(QNPrimaryButtonStyle())
                    }
                } else {
                    Text(L("아직 놀 재료가 부족해요."))
                        .font(QNFont.body(13))
                        .foregroundStyle(QNColor.textSoft)
                    Text(L("글을 읽거나 궁금한 단어를 누르면 여기에 짝이 생겨요."))
                        .font(QNFont.caption(11))
                        .foregroundStyle(QNColor.muted)
                }

                if content.availableModes.count > 1 {
                    otherGames(content: content, recommended: recommended)
                }
            }
        }
    }

    private func otherGames(content: GameContent, recommended: GameMode?) -> some View {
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

    // MARK: - Tabs

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases) { item in
                Button {
                    withAnimation(.easeOut(duration: 0.16)) { tab = item }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 10, weight: .medium))
                        Text(item.title)
                            .font(QNFont.caption(12).weight(tab == item ? .semibold : .regular))
                    }
                    .foregroundStyle(tab == item ? QNColor.text : QNColor.muted)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                            .fill(tab == item ? QNColor.surface : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                            .strokeBorder(tab == item ? QNColor.line : Color.clear, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.7))
        )
        .frame(maxWidth: 420)
    }

    // MARK: - Kana

    private var kanaSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle(L("히라가나"), detail: L("%d / 46 만남", model.knownHiraganaCount)) {
                if !model.recentlyNewCharacters.isEmpty {
                    Text(L("새로 만난 글자 %d", model.recentlyNewCharacters.count))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.gold)
                }
            }

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(Array(ReadingModel.hiraganaRows[0].enumerated()), id: \.offset) { column, _ in
                        Text(columnHeader(column))
                            .font(QNFont.caption(9.5).weight(.medium))
                            .foregroundStyle(QNColor.faint)
                            .frame(maxWidth: .infinity)
                    }
                }
                ForEach(Array(ReadingModel.hiraganaRows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 6) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, kana in
                            if let kana {
                                kanaCell(kana)
                            } else {
                                Color.clear
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                            }
                        }
                    }
                }
            }

            HStack(spacing: 7) {
                legendDot(color: QNColor.gold, text: L("새로 만남"))
                legendDot(color: QNColor.jade, text: L("만남"))
                legendDot(color: QNColor.surface3, text: L("아직"))
                Spacer()
                Text(L("따라 쓰기·퀴즈 없음. 다시 만나면 충분해요."))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }
            .padding(.top, 2)

            disclosureBlock(
                title: L("가타카나"),
                detail: L("%d / 46", model.knownKatakanaCount),
                expanded: $showingKatakana
            ) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 10), spacing: 6) {
                    ForEach(ReadingModel.hiragana.map(katakana), id: \.self) { kana in
                        kanaCell(kana)
                    }
                }
                .padding(.top, 10)
            }
        }
    }

    private func columnHeader(_ index: Int) -> String {
        ["あ", "か", "さ", "た", "な", "は", "ま", "や", "ら", "わ"][safe: index] ?? ""
    }

    private func kanaCell(_ kana: String) -> some View {
        let known = model.knownSet.contains(kana)
        let isNew = model.recentlyNewCharacters.contains(kana)
        return VStack(spacing: 0) {
            Text(kana)
                .font(.system(size: 17, weight: known ? .medium : .regular))
                .foregroundStyle(known ? QNColor.text : QNColor.faint.opacity(0.75))
            Text(MiniDictionary.kanaLabel(kana))
                .font(.system(size: 8.5))
                .foregroundStyle(known ? QNColor.muted : QNColor.faint.opacity(0.6))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 46)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(known ? (isNew ? QNColor.gold.opacity(0.14) : QNColor.surface) : QNColor.surface.opacity(0.35))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(
                    isNew ? QNColor.gold.opacity(0.55) : (known ? QNColor.line : QNColor.line.opacity(0.5)),
                    lineWidth: 1
                )
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kana), \(MiniDictionary.kanaLabel(kana))")
        .accessibilityValue(known ? L("만남") : L("아직"))
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
                .font(QNFont.caption(9.5))
                .foregroundStyle(QNColor.faint)
        }
    }

    private func disclosureBlock<Content: View>(
        title: String,
        detail: String,
        expanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeOut(duration: 0.18)) { expanded.wrappedValue.toggle() }
            } label: {
                HStack(spacing: 7) {
                    Text(title)
                        .font(QNFont.body(12.5).weight(.medium))
                        .foregroundStyle(QNColor.text)
                    Text(detail)
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                    Spacer()
                    Image(systemName: expanded.wrappedValue ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(QNColor.muted)
                }
                .padding(12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded.wrappedValue {
                content()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .fill(QNColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .strokeBorder(QNColor.line, lineWidth: 1)
        )
    }

    // MARK: - Kanji

    private var kanjiSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(L("만난 한자"), detail: L("%d자", model.knownKanji.count)) {
                if let latest = model.knownKanji.first {
                    Text(L("최근 · %@", latest.character))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                }
            }

            if model.knownKanji.isEmpty {
                emptyBlock(
                    symbol: "character.book.closed",
                    title: L("아직 만난 한자가 없어요"),
                    detail: L("글을 재생하거나 단어를 누르면 한자가 자동으로 담겨요.")
                )
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88, maximum: 120), spacing: 8)], spacing: 8) {
                    ForEach(model.knownKanji, id: \.character) { entry in
                        kanjiCard(entry)
                    }
                }
            }
        }
    }

    private func kanjiCard(_ entry: KnownCharacter) -> some View {
        let reading = MiniDictionary.characterReading(entry.character)
        let meaning = MiniDictionary.characterMeaning(entry.character)
        return VStack(spacing: 2) {
            Text(entry.character)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(QNColor.text)
            Text(reading)
                .font(.system(size: 9.5))
                .foregroundStyle(QNColor.jade)
                .lineLimit(1)
            Text(meaning)
                .font(.system(size: 9.5))
                .foregroundStyle(QNColor.muted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .strokeBorder(QNColor.line, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.character), \(reading), \(meaning)")
    }

    // MARK: - Words

    private var wordsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(L("단어장"), detail: L("%d개", model.recentWordTaps.count)) {
                EmptyView()
            }

            if model.recentWordTaps.isEmpty {
                emptyBlock(
                    symbol: "bookmark",
                    title: L("아직 담은 단어가 없어요"),
                    detail: L("본문에서 궁금한 단어를 누르면 발음과 뜻을 보여드려요.")
                )
            } else {
                VStack(spacing: 6) {
                    ForEach(model.recentWordTaps) { tap in
                        HStack(spacing: 12) {
                            Text(tap.word)
                                .font(QNFont.jp(19, weight: .medium))
                                .foregroundStyle(QNColor.text)
                                .frame(minWidth: 58, alignment: .leading)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(tap.reading)
                                    .font(QNFont.pron(11.5))
                                    .foregroundStyle(QNColor.jade)
                                Text(tap.meaning.isEmpty ? L("뜻 준비 중") : tap.meaning)
                                    .font(QNFont.meaning(12))
                                    .foregroundStyle(tap.meaning.isEmpty ? QNColor.faint : QNColor.textSoft)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if let article = model.article(with: tap.articleID) {
                                Button {
                                    model.open(article: article)
                                } label: {
                                    Text(article.title)
                                        .font(QNFont.caption(10))
                                        .foregroundStyle(QNColor.muted)
                                        .lineLimit(1)
                                }
                                .buttonStyle(.plain)
                                .frame(maxWidth: 160, alignment: .trailing)
                            }
                            Text(QNFormat.age(tap.tappedAt))
                                .font(QNFont.caption(9.5))
                                .foregroundStyle(QNColor.faint)
                                .frame(width: 48, alignment: .trailing)
                            Button {
                                let spoken = tap.language == .japanese ? tap.reading : tap.word
                                model.speech.speakText(
                                    spoken,
                                    configuration: model.speechConfiguration(for: tap.language)
                                )
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.system(size: 9))
                                    .foregroundStyle(QNColor.muted)
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(QNColor.surface2))
                            }
                            .buttonStyle(.plain)
                            .help(L("발음 듣기"))
                            .accessibilityLabel(L("발음 듣기"))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                                .fill(QNColor.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                                .strokeBorder(QNColor.line.opacity(0.8), lineWidth: 1)
                        )
                    }
                }
            }
        }
    }

    // MARK: - Metrics

    private var metricsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle(L("5% 미터"), detail: L("고유 글자 커버리지")) {
                Text("\\(overall.percent, specifier: \"%.1f\")%")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(QNColor.text)
            }

            QNCard(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("모은 글자 %d개 중 %d개를 알아요.", overall.collected, overall.known))
                        .font(QNFont.caption(11))
                        .foregroundStyle(QNColor.muted)
                    QNMeter(value: overall.percent, height: 6)
                    Text(L("5%는 성공이지 결승선이 아니에요. 더 읽고 싶을 때만 이어서 읽어요."))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                }
            }

            let ranked = model.data.articles
                .map { ($0, model.percent(for: $0)) }
                .sorted { $0.1 > $1.1 }
                .prefix(6)

            if ranked.isEmpty {
                emptyBlock(symbol: "chart.bar", title: L("아직 기록이 없어요"), detail: L("글을 하나 읽으면 여기에 커버리지가 쌓여요."))
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(ranked), id: \.0.id) { article, percent in
                        Button {
                            model.open(article: article)
                        } label: {
                            HStack(alignment: .center, spacing: 10) {
                                QNRing(value: percent, size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(article.title)
                                        .font(QNFont.jp(12.5, weight: .medium))
                                        .foregroundStyle(QNColor.text)
                                        .lineLimit(1)
                                    Text(percent >= 5 ? L("5% 달성 — 읽을 수 있어요") : L("%.1f%%만 더", 5 - percent))
                                        .font(QNFont.caption(10))
                                        .foregroundStyle(percent >= 5 ? QNColor.jade : QNColor.muted)
                                }
                                Spacer()
                                Text(CategoryCatalog.label(article.category, language: article.language))
                                    .font(QNFont.caption(10))
                                    .foregroundStyle(QNColor.faint)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                                    .fill(QNColor.surface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                                    .strokeBorder(QNColor.line.opacity(0.8), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            dailyReadout
        }
    }

    private var dailyReadout: some View {
        let days = lastSevenDays()
        let maxSentences = max(1, days.map(\.1.sentencesRead).max() ?? 1)
        return VStack(alignment: .leading, spacing: 8) {
            Text(L("최근 7일"))
                .font(QNFont.caption(11).weight(.semibold))
                .foregroundStyle(QNColor.muted)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, item in
                    let stat = item.1
                    VStack(spacing: 4) {
                        Text("\(stat.sentencesRead)")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(stat.sentencesRead > 0 ? QNColor.textSoft : QNColor.faint)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(stat.sentencesRead > 0 ? QNColor.accent.opacity(0.75) : QNColor.surface3)
                            .frame(height: max(4, 42 * CGFloat(stat.sentencesRead) / CGFloat(maxSentences)))
                        Text(item.0)
                            .font(.system(size: 8.5))
                            .foregroundStyle(QNColor.faint)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                    .fill(QNColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                    .strokeBorder(QNColor.line, lineWidth: 1)
            )
        }
    }

    private func lastSevenDays() -> [(String, DailyStat)] {
        var calendar = Calendar.current
        calendar.timeZone = .current
        var result: [(String, DailyStat)] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { continue }
            let key = QNDate.dayKey(date)
            let label = date.formatted(.dateTime.weekday(.narrow))
            result.append((label, model.data.dailyStats[key] ?? DailyStat(dateKey: key)))
        }
        return result
    }

    // MARK: - Shared

    private func sectionTitle<Accessory: View>(
        _ title: String,
        detail: String,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(title)
                .font(QNFont.title(15))
                .foregroundStyle(QNColor.text)
            Text(detail)
                .font(QNFont.caption(10.5))
                .foregroundStyle(QNColor.faint)
            Spacer()
            accessory()
        }
    }

    private func emptyBlock(symbol: String, title: String, detail: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 20))
                .foregroundStyle(QNColor.faint)
            Text(title)
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNColor.text)
            Text(detail)
                .font(QNFont.caption(11))
                .foregroundStyle(QNColor.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .background(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .fill(QNColor.surface.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .strokeBorder(QNColor.line, lineWidth: 1)
        )
    }

    private var footnote: some View {
        Text(L("점수는 없어요. 읽으면서 자동으로 담겼어요."))
            .font(QNFont.caption(10))
            .foregroundStyle(QNColor.faint)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    private func katakana(_ hiragana: String) -> String {
        guard let scalar = hiragana.unicodeScalars.first,
              scalar.value >= 0x3041, scalar.value <= 0x3096,
              let converted = UnicodeScalar(scalar.value + 0x60) else { return hiragana }
        return String(Character(converted))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
