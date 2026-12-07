import SwiftUI
import AppKit
import QuickHeadlineCore

/// 릴리스 노트 시트. 설정 창과 메뉴바 전용 창이 함께 쓴다.
/// `onClose`가 nil이면 설정 경로로 보고 `.dismiss()`로 닫는다.
struct UpdateNotesSheet: View {
    let update: AvailableUpdate
    var onOpenRelease: () -> Void
    var onClose: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    private var blocks: [ReleaseNoteBlock] {
        ReleaseNoteMarkdown.blocks(from: update.notes)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Rectangle().fill(QNColor.line).frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    if blocks.isEmpty {
                        Text(L("릴리스 페이지에서 변경 사항을 확인해 주세요."))
                            .font(QNFont.body(13))
                            .foregroundStyle(QNColor.textSoft)
                    } else {
                        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                            blockView(block)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 380)
            Rectangle().fill(QNColor.line).frame(height: 1)
            footer
        }
        .frame(width: 540)
        .background(QNColor.bg)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 11) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(QNColor.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text(L("QuickHeadline %@", update.version))
                    .font(QNFont.title(17))
                    .foregroundStyle(QNColor.text)
                Text(L("새 버전이 나왔어요. 내려받아 직접 설치해요."))
                    .font(QNFont.caption(11))
                    .foregroundStyle(QNColor.faint)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text(L("설치 파일은 릴리스 페이지에서 받아요."))
                .font(QNFont.caption(10))
                .foregroundStyle(QNColor.faint)
            Spacer()
            Button(L("나중에")) {
                close()
            }
            .buttonStyle(QNSecondaryButtonStyle())

            Button(L("릴리스 페이지 열기")) {
                onOpenRelease()
                close()
            }
            .buttonStyle(QNPrimaryButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
    }

    @ViewBuilder
    private func blockView(_ block: ReleaseNoteBlock) -> some View {
        switch block {
        case .heading(let text, let level):
            Text(styledInline(text, size: level <= 2 ? 16 : 13.5, bold: true))
                .foregroundStyle(QNColor.text)
                .padding(.top, level <= 2 ? 5 : 2)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text("•")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(QNColor.gold)
                    .frame(width: 8, alignment: .center)
                Text(styledInline(text, size: 12.5))
                    .foregroundStyle(QNColor.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .numbered(let text, let marker):
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(marker)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(QNColor.faint)
                    .frame(minWidth: 16, alignment: .trailing)
                Text(styledInline(text, size: 12.5))
                    .foregroundStyle(QNColor.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .quote(let text):
            HStack(alignment: .top, spacing: 8) {
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(QNColor.lineStrong)
                    .frame(width: 2)
                Text(styledInline(text, size: 12.5))
                    .foregroundStyle(QNColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 1)
        case .code(let text):
            Text(text)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(QNColor.textSoft)
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                        .fill(QNColor.surface2)
                )
        case .paragraph(let text):
            Text(styledInline(text, size: 12.5))
                .foregroundStyle(QNColor.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        case .rule:
            Rectangle()
                .fill(QNColor.line)
                .frame(height: 1)
                .padding(.vertical, 3)
        }
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    /// 인라인(굵기·기울임·코드)만 해석하고, 글꼴은 run마다 직접 넣는다.
    /// `Text(AttributedString)` 뒤의 `.font()`는 볼드 특성을 덮어쓰므로 붙이지 않는다.
    private func styledInline(_ text: String, size: CGFloat, bold: Bool = false) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        var attributed = (try? AttributedString(markdown: text, options: options))
            ?? AttributedString(text)
        for run in attributed.runs {
            var font = Font.system(size: size)
            let intent = run.inlinePresentationIntent
            if bold || intent?.contains(.stronglyEmphasized) == true {
                font = font.bold()
            }
            if intent?.contains(.emphasized) == true {
                font = font.italic()
            }
            if intent?.contains(.code) == true {
                font = Font.system(size: size, design: .monospaced)
            }
            attributed[run.range].font = font
        }
        return attributed
    }
}

// MARK: - Minimal markdown blocks

/// 릴리스 노트는 제목·글머리·인용·코드·문단만 있으면 충분하다.
/// 줄 단위로 블록을 나눠 SwiftUI `Text`가 개행을 유지하게 한다.
enum ReleaseNoteBlock: Equatable {
    case heading(String, level: Int)
    case bullet(String)
    case numbered(String, marker: String)
    case quote(String)
    case code(String)
    case paragraph(String)
    case rule
}

enum ReleaseNoteMarkdown {
    static func blocks(from text: String) -> [ReleaseNoteBlock] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var blocks: [ReleaseNoteBlock] = []
        var paragraph: [String] = []
        var codeLines: [String] = []
        var inCode = false

        func flushParagraph() {
            guard !paragraph.isEmpty else { return }
            blocks.append(.paragraph(paragraph.joined(separator: " ")))
            paragraph.removeAll()
        }

        for rawLine in trimmed.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)

            if line.hasPrefix("```") {
                flushParagraph()
                if inCode {
                    blocks.append(.code(codeLines.joined(separator: "\n")))
                    codeLines.removeAll()
                    inCode = false
                } else {
                    inCode = true
                }
                continue
            }
            if inCode {
                codeLines.append(rawLine)
                continue
            }
            if line.isEmpty {
                flushParagraph()
                continue
            }
            if line == "---" || line == "***" || line == "___" {
                flushParagraph()
                blocks.append(.rule)
                continue
            }
            if line.hasPrefix("#") {
                flushParagraph()
                let hashes = line.prefix(while: { $0 == "#" })
                let title = line.dropFirst(hashes.count).trimmingCharacters(in: .whitespaces)
                if !title.isEmpty {
                    blocks.append(.heading(title, level: hashes.count))
                }
                continue
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") {
                flushParagraph()
                blocks.append(.bullet(String(line.dropFirst(2))))
                continue
            }
            if line.hasPrefix("> ") {
                flushParagraph()
                blocks.append(.quote(String(line.dropFirst(2))))
                continue
            }
            if let dot = line.firstIndex(of: "."),
               line[line.startIndex..<dot].allSatisfy(\.isNumber),
               line.index(after: dot) < line.endIndex,
               line[line.index(after: dot)] == " " {
                flushParagraph()
                let marker = String(line[line.startIndex...dot])
                let body = String(line[line.index(dot, offsetBy: 2)...])
                blocks.append(.numbered(body, marker: marker))
                continue
            }
            paragraph.append(line)
        }

        if inCode, !codeLines.isEmpty {
            blocks.append(.code(codeLines.joined(separator: "\n")))
        }
        flushParagraph()
        return blocks
    }
}
