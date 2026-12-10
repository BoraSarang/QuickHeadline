import SwiftUI
import QuickHeadlineCore

struct FeedView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openSettings) private var openSettings

    private var isUnreadMode: Bool {
        model.section == .feed && model.showingUnreadOnly
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let error = model.lastError {
                errorBanner(error)
            }
            filterBar
            Divider().overlay(QNColor.line)
            content
        }
        .background(QNColor.bg)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(isUnreadMode ? L("새 소식") : L("전체 글"))
                        .font(QNFont.display(26))
                        .foregroundStyle(QNColor.text)
                    HStack(spacing: 6) {
                        Text(subtitle)
                            .font(QNFont.caption(11.5))
                            .foregroundStyle(QNColor.muted)
                        if model.isCollecting {
                            ProgressView()
                                .controlSize(.mini)
                                .scaleEffect(0.7)
                        }
                    }
                }
                Spacer()
                HStack(spacing: 8) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(QNColor.accent)
                            .frame(width: 5, height: 5)
                        Text(L("읽지 않은 글 %d", model.unreadCount))
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNColor.textSoft)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(QNColor.surface2))

                    QNIconButton(systemName: "arrow.clockwise", help: L("새 글 확인")) {
                        model.refreshNow()
                    }
                }
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 22)
        .padding(.bottom, 12)
    }

    private var subtitle: String {
        guard let last = model.lastCollectedAt else { return L("아직 수집 전 · 30분마다 확인해요") }
        return L("마지막 수집 %@ · %d분마다 확인해요", QNFormat.age(last), model.settings.collectIntervalMinutes)
    }

    // MARK: - Filters

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                filterChip(title: L("전체"), count: model.articles.count, category: nil)
                ForEach(model.sourceCategories, id: \.self) { category in
                    filterChip(
                        title: CategoryCatalog.label(category, language: model.settings.selectedLanguage),
                        count: model.categoryCount(category),
                        category: category
                    )
                }
                if model.selectedCategory != nil {
                    Button(L("필터 지우기")) {
                        model.selectedCategory = nil
                    }
                    .buttonStyle(.plain)
                    .font(QNFont.caption(11))
                    .foregroundStyle(QNColor.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 12)
        }
    }

    private func filterChip(title: String, count: Int, category: String?) -> some View {
        let selected = model.selectedCategory == category
        return Button {
            model.selectedCategory = category
        } label: {
            HStack(spacing: 5) {
                Text(title)
                    .font(QNFont.caption(12).weight(selected ? .semibold : .regular))
                Text("\(count)")
                    .font(.system(size: 10, weight: .medium))
                    .opacity(0.7)
            }
            .foregroundStyle(selected ? QNColor.accentInk : QNColor.textSoft)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? QNColor.accent : QNColor.surface2)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if model.currentFeedArticles.isEmpty {
            emptyState
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(model.currentFeedArticles) { article in
                        FeedRow(article: article)
                            .environmentObject(model)
                    }
                    footer
                }
                .padding(.horizontal, 26)
                .padding(.top, 16)
                .padding(.bottom, 28)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock")
                .font(.system(size: 9))
            Text(L("본문은 개인 열람용으로만 캐시해요. 원문 링크와 글쓴이를 함께 표시합니다."))
                .font(QNFont.caption(10.5))
        }
        .foregroundStyle(QNColor.faint)
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 14)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(QNColor.accent.opacity(0.10))
                    .frame(width: 58, height: 58)
                Text("あ")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(QNColor.accent)
            }
            if isUnreadMode {
                Text(L("오늘의 새 소식은 다 봤어요"))
                    .font(QNFont.title(17))
                    .foregroundStyle(QNColor.text)
                Text(L("모은 글은 그대로 있어요. 읽지 않은 글이 생기면 다시 알려드릴게요."))
                    .font(QNFont.body(12.5))
                    .foregroundStyle(QNColor.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
                Button(L("전체 글 보기")) {
                    model.showingUnreadOnly = false
                    model.section = .allArticles
                }
                .buttonStyle(QNSecondaryButtonStyle())
            } else {
                Text(L("아직 모은 글이 없어요"))
                    .font(QNFont.title(17))
                    .foregroundStyle(QNColor.text)
                Text(L("관심 있는 카테고리를 하나 골라 주세요. 새 note 글이 여기에 조용히 쌓여요."))
                    .font(QNFont.body(12.5))
                    .foregroundStyle(QNColor.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
                HStack(spacing: 8) {
                    Button(L("새 글 확인")) {
                        model.refreshNow()
                    }
                    .buttonStyle(QNPrimaryButtonStyle())
                    Button(L("카테고리 고르기")) {
                        model.settingsPage = .categories
                        openSettings()
                    }
                    .buttonStyle(QNSecondaryButtonStyle())
                }
            }
        }
        .padding(30)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(QNColor.gold)
            Text(message)
                .font(QNFont.caption(11.5))
                .foregroundStyle(QNColor.textSoft)
                .lineLimit(2)
            Spacer()
            Button(L("지금 다시 시도")) {
                model.refreshNow()
            }
            .buttonStyle(.plain)
            .font(QNFont.caption(11).weight(.semibold))
            .foregroundStyle(QNColor.accent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.gold.opacity(0.09))
        )
        .padding(.horizontal, 26)
        .padding(.bottom, 8)
    }
}

private struct FeedRow: View {
    @EnvironmentObject private var model: AppModel
    let article: Article
    @State private var hovering = false

    private var percent: Double { model.percent(for: article) }
    private var unread: Bool { model.isUnread(article) }
    private var display: LanguageDisplay { model.settings.display(for: article.language) }
    private var showsMiddleLine: Bool {
        switch article.language {
        case .japanese: return display.showPronunciation
        case .english: return display.showGlossary
        }
    }

    var body: some View {
        Button {
            model.open(article: article)
        } label: {
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        if unread {
                            Circle()
                                .fill(QNColor.accent)
                                .frame(width: 6, height: 6)
                        }
                        QNPill(text: CategoryCatalog.label(article.category, language: article.language))
                        Text(article.author)
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNColor.muted)
                            .lineLimit(1)
                        Text("·")
                            .foregroundStyle(QNColor.faint)
                        Text(L("%d분", article.readingMinutes))
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNColor.muted)
                        if article.isSample {
                            QNPill(text: L("예시"), color: QNColor.gold)
                        }
                        if article.isPaid {
                            QNPill(text: L("미리보기"), color: QNColor.muted)
                        }
                        Spacer()
                    }

                    ThreeLineTitle(
                        japanese: article.title,
                        pronunciation: article.middleLineText,
                        meaning: article.titleMeaning,
                        jpSize: 19,
                        pronSize: 11.5,
                        meaningSize: 12.5,
                        spacing: 3,
                        showFurigana: article.language == .japanese && display.showFurigana,
                        meaningPending: article.titleMeaning.isEmpty,
                        showPronunciation: showsMiddleLine,
                        showMeaning: display.showMeaning
                    )
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 7) {
                    if article.language.usesCharacterCoverage {
                        QNRing(value: percent, size: 42)
                    }
                    Text(QNFormat.age(article.publishedAt))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                }
                .frame(width: 58)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                    .fill(hovering ? QNColor.surface2.opacity(0.6) : QNColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                    .strokeBorder(hovering ? QNColor.lineStrong : QNColor.line.opacity(0.7), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: QN.rLG, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(
            [article.title, article.middleLineText, article.titleMeaning]
                .filter { !$0.isEmpty }
                .joined(separator: ", ")
        )
    }
}
