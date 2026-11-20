import SwiftUI
import AppKit

struct DebugPanelView: View {
    @ObservedObject private var store = DebugLogStore.shared
    @Environment(\.dismiss) private var dismiss

    @State private var level: LogLevel? = nil
    @State private var feature: String? = nil

    private var features: [String] {
        Array(Set(store.entries.map(\.feature))).sorted()
    }

    private var filtered: [LogEntry] {
        store.entries.filter { entry in
            (level == nil || entry.level == level) && (feature == nil || entry.feature == feature)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("디버그 로그"))
                        .font(QNFont.title(18))
                        .foregroundStyle(QNColor.text)
                    Text(L("%d개 · 민감 정보는 ***로 가려져요", store.entries.count))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.muted)
                }
                Spacer()
                Button(L("복사")) {
                    let text = filtered.map { entry in
                        let suffix = entry.code.map { " code=\($0)" } ?? ""
                        return "[\(entry.level.rawValue)] [\(entry.feature)] \(entry.message)\(suffix)"
                    }.joined(separator: "\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .buttonStyle(QNSecondaryButtonStyle())
                Button(L("지우기")) {
                    store.clear()
                }
                .buttonStyle(QNSecondaryButtonStyle())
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
            .padding(.bottom, 12)

            HStack(spacing: 6) {
                chip(L("전체"), selected: level == nil) { level = nil }
                ForEach([LogLevel.info, .warn, .error, .perf, .cache], id: \.rawValue) { item in
                    chip(item.rawValue, selected: level == item) { level = item }
                }
                Spacer()
                Picker("", selection: Binding(
                    get: { feature ?? "" },
                    set: { feature = $0.isEmpty ? nil : $0 }
                )) {
                    Text(L("모든 기능")).tag("")
                    ForEach(features, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 130)
            }
            .padding(.bottom, 10)

            Rectangle().fill(QNColor.line).frame(height: 1)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if filtered.isEmpty {
                        Text(L("아직 기록이 없어요."))
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNColor.faint)
                            .padding(.vertical, 26)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    ForEach(filtered) { entry in
                        row(entry)
                        Rectangle()
                            .fill(QNColor.line.opacity(0.6))
                            .frame(height: 1)
                    }
                }
            }
            .frame(height: 360)
        }
        .padding(20)
        .frame(width: 640)
        .background(QNColor.bg)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? QNColor.accentInk : QNColor.textSoft)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(selected ? QNColor.accent : QNColor.surface2))
        }
        .buttonStyle(.plain)
    }

    private func row(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(entry.date.formatted(.dateTime.hour().minute().second()))
                .font(.system(size: 9.5).monospacedDigit())
                .foregroundStyle(QNColor.faint)
                .frame(width: 62, alignment: .leading)
            Text(entry.level.rawValue)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(color(for: entry.level))
                .frame(width: 42, alignment: .leading)
            Text(entry.feature)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(QNColor.muted)
                .frame(width: 58, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.message)
                    .font(.system(size: 10.5))
                    .foregroundStyle(QNColor.textSoft)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if let code = entry.code {
                    Text("code=\(code)")
                        .font(.system(size: 9))
                        .foregroundStyle(QNColor.danger.opacity(0.8))
                        .textSelection(.enabled)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }

    private func color(for level: LogLevel) -> Color {
        switch level {
        case .error: return QNColor.danger
        case .warn: return QNColor.gold
        case .perf: return QNColor.jade
        case .cache: return QNColor.muted
        case .info: return QNColor.textSoft
        }
    }
}
