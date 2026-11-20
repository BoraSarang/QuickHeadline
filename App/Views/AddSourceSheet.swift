import SwiftUI
import QuickHeadlineCore

struct AddSourceSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var rawURL = ""
    @State private var category: String = "旅行"
    @State private var error: String?

    private var parsed: ParsedSourceURL? {
        SourceURLParser.parse(rawURL)
    }

    private var activeLanguage: ContentLanguage {
        parsed?.language ?? model.settings.selectedLanguage
    }

    private var kindLabel: String? {
        guard let parsed else { return nil }
        switch parsed.kind {
        case .creator: return L("크리에이터 RSS")
        case .magazine: return L("매거진 RSS")
        case .hashtag: return L("해시태그 RSS")
        case .article: return L("개별 글")
        case .feed: return L("RSS 피드")
        case .bundled: return L("번들")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("소스 추가"))
                        .font(QNFont.display(20))
                        .foregroundStyle(QNColor.text)
                    Text(L("note.com 주소나 영어권 RSS·기사 주소를 넣어 주세요."))
                        .font(QNFont.caption(11))
                        .foregroundStyle(QNColor.muted)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(QNColor.muted)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(QNColor.surface2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("닫기"))
            }
            .padding(.bottom, 18)

            VStack(alignment: .leading, spacing: 7) {
                Text(L("주소"))
                    .font(QNFont.caption(10.5).weight(.semibold))
                    .foregroundStyle(QNColor.textSoft)
                HStack(spacing: 6) {
                    Image(systemName: "link")
                        .font(.system(size: 10))
                        .foregroundStyle(QNColor.faint)
                    TextField("note.com/hikari_tabi", text: $rawURL)
                        .textFieldStyle(.plain)
                        .font(QNFont.body(12.5))
                        .onSubmit(add)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                        .fill(QNColor.surface2.opacity(0.6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                        .strokeBorder(QNColor.line, lineWidth: 1)
                )

                if let parsed, let kindLabel {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(QNColor.jade)
                        Text(kindLabel)
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.textSoft)
                        Text(parsed.canonicalURL.absoluteString.replacingOccurrences(of: "https://", with: ""))
                            .font(QNFont.caption(10))
                            .foregroundStyle(QNColor.faint)
                            .lineLimit(1)
                        Spacer()
                    }
                } else if !rawURL.isEmpty {
                    Text(L("주소를 확인해 주세요."))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.danger)
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(L("카테고리"))
                    .font(QNFont.caption(10.5).weight(.semibold))
                    .foregroundStyle(QNColor.textSoft)
                Picker("", selection: $category) {
                    ForEach(CategoryCatalog.items(for: activeLanguage)) { item in
                        Text("\(activeLanguage == .japanese ? item.japanese : item.english) · \(L(item.korean))")
                            .tag(item.japanese)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: 240, alignment: .leading)
            }
            .padding(.top, 14)

            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("이런 주소를 넣을 수 있어요"))
                        .font(QNFont.caption(10.5).weight(.semibold))
                        .foregroundStyle(QNColor.textSoft)
                    FlowLayout(horizontalSpacing: 5, verticalSpacing: 5) {
                        ForEach(suggestions, id: \.self) { value in
                            Button {
                                rawURL = value
                                error = nil
                                syncCategory()
                            } label: {
                                Text(value)
                                    .font(QNFont.caption(10))
                                    .foregroundStyle(QNColor.textSoft)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(QNColor.surface2))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.top, 16)
            }

            if let error {
                Text(error)
                    .font(QNFont.caption(11))
                    .foregroundStyle(QNColor.danger)
                    .padding(.top, 10)
            }

            Spacer(minLength: 16)

            HStack(spacing: 8) {
                Text(L("공개 RSS와 공개 기사만 확인해요. 계정·추적 없음."))
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(QNColor.faint)
                Spacer()
                Button(L("취소")) {
                    dismiss()
                }
                .buttonStyle(QNSecondaryButtonStyle())
                Button(L("추가")) {
                    add()
                }
                .buttonStyle(QNPrimaryButtonStyle())
                .disabled(parsed == nil)
            }
        }
        .padding(22)
        .frame(width: 500)
        .background(QNColor.bg)
        .onChange(of: rawURL) { _, _ in syncCategory() }
        .onAppear { syncCategory() }
    }

    private var suggestions: [String] {
        ["note.com/hashtag/旅行", "note.com/hashtag/暮らし",
         "theguardian.com/travel/rss", "feeds.bbci.co.uk/news/rss.xml"]
    }

    private func syncCategory() {
        guard let parsed else { return }
        let allowed = Set(CategoryCatalog.items(for: parsed.language).map(\.japanese))
        if !allowed.contains(category) {
            category = parsed.suggestedCategory
        }
    }

    private func add() {
        guard let parsed else {
            error = L("주소를 확인해 주세요.")
            return
        }
        if let message = model.addSource(urlString: parsed.canonicalURL.absoluteString, category: category) {
            error = message
        } else {
            dismiss()
        }
    }
}
