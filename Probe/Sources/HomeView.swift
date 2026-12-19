import SwiftUI

/// The example is bundled copy. Switching sections never starts a capture or request.
struct HomeView: View {
    enum Destination { case notebook, result, settings, diagnostics, help }
    final class Status: ObservableObject {
        @Published var access = false
        @Published var pressure = false
        @Published var shortcut = false
    }
    @ObservedObject var status: Status
    let open: (Destination) -> Void
    @State private var section = 0
    private let ink = Color(red: 0.07, green: 0.24, blue: 0.23)
    private let gold = Color(red: 1, green: 0.82, blue: 0.46)

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Image(systemName: "book.closed.fill").font(.title2).foregroundStyle(.teal)
                Text("SelectEnglish").font(.system(size: 21, weight: .bold, design: .serif))
                Spacer()
                Button { open(.diagnostics) } label: { Label("取词诊断", systemImage: "waveform.path.ecg") }
                Button { open(.settings) } label: { Label("AI 设置", systemImage: "gearshape") }
            }
            example
            HStack(spacing: 14) {
                shortcut("我的收藏", "浏览、搜索与复习", "bookmark.fill", .orange, .notebook)
                shortcut("显示翻译", "打开取词浮窗", "text.bubble.fill", .teal, .result)
                shortcut("取词指南", "重按或按 ⌃⌥⌘T", "hand.tap.fill", .indigo, .help)
            }
            HStack(spacing: 16) {
                indicator("辅助功能", status.access)
                indicator("重按监听", status.pressure)
                indicator("⌃⌥⌘T", status.shortcut)
                Spacer()
                Text("选中英文后重按或使用快捷键").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(30)
        .frame(minWidth: 720, maxWidth: .infinity, minHeight: 500, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func indicator(_ name: String, _ enabled: Bool) -> some View {
        Label {
            Text(name + (enabled ? " 已启用" : " 未启用"))
        } icon: {
            Image(systemName: enabled ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(enabled ? Color.teal : Color.orange)
        }.foregroundStyle(.secondary)
    }

    private var example: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("READING NOTES").tracking(2).font(.caption.bold()).foregroundStyle(gold)
                Spacer()
                Text("本地示例").font(.caption).foregroundStyle(.white.opacity(0.8))
            }
            (Text("A little ").foregroundColor(.white) + Text("curiosity").foregroundColor(gold)
                + Text(" can ").foregroundColor(.white) + Text("open doors").foregroundColor(gold)
                + Text(".").foregroundColor(.white))
                .font(.system(size: 32, weight: .medium, design: .serif))
            HStack(spacing: 20) {
                ForEach(["生词", "整句解释", "固定表达"].indices, id: \.self) { index in
                    Button { section = index } label: {
                        Text(["生词", "整句解释", "固定表达"][index])
                            .font(.body.weight(.semibold))
                            .foregroundStyle(section == index ? gold : Color.white)
                            .padding(.vertical, 6)
                            .overlay(alignment: .bottom) { if section == index { Capsule().fill(gold).frame(height: 2) } }
                    }.buttonStyle(.plain).accessibilityAddTraits(section == index ? .isSelected : [])
                }
            }
            Text(["curiosity   /   名词    好奇心，求知欲", "一点好奇心，就能为你打开新的大门。", "open doors   /   打开机会之门，带来新的可能"][section])
                .font(.system(size: 17)).foregroundStyle(.white).textSelection(.enabled)
        }
        .padding(30)
        .background(LinearGradient(colors: [ink, Color(red: 0.11, green: 0.35, blue: 0.33)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 20))
    }

    private func shortcut(_ title: String, _ subtitle: String, _ symbol: String,
                          _ tint: Color, _ destination: Destination) -> some View {
        Button { open(destination) } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Image(systemName: symbol).foregroundStyle(tint).font(.title2)
                    Spacer()
                    Image(systemName: "arrow.up.right").foregroundStyle(.secondary)
                }
                Text(title).font(.headline)
                Text(subtitle).foregroundStyle(.secondary)
            }
            .padding(16).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
