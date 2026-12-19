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
    private enum Section: String, CaseIterable {
        case word = "生词", sentence = "整句解释", phrase = "固定表达"
        var explanation: String {
            switch self {
            case .word: return "curiosity   /   名词    好奇心，求知欲"
            case .sentence: return "一点好奇心，就能为你打开新的大门。"
            case .phrase: return "open doors   /   打开机会之门，带来新的可能"
            }
        }
    }
    @State private var section: Section = .word
    @State private var hover: Destination?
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
            (Text("A little ").foregroundColor(.white) + Text("curiosity").foregroundColor(section == .phrase ? .white : gold)
                + Text(" can ").foregroundColor(.white) + Text("open doors").foregroundColor(section == .word ? .white : gold)
                + Text(".").foregroundColor(.white))
                .font(.system(size: 32, weight: .medium, design: .serif))
            HStack(spacing: 20) {
                ForEach(Section.allCases, id: \.self) { index in
                    Button { section = index } label: {
                        Text(index.rawValue)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(section == index ? gold : Color.white)
                            .padding(.vertical, 6)
                            .overlay(alignment: .bottom) { if section == index { Capsule().fill(gold).frame(height: 2) } }
                    }.buttonStyle(.plain).accessibilityAddTraits(section == index ? .isSelected : [])
                }
            }
            Text(section.explanation)
                .font(.system(size: 17)).foregroundStyle(.white).textSelection(.enabled)
        }
        .padding(30)
        .background(alignment: .bottomTrailing) {
            BookIllustration().stroke(gold.opacity(0.7), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                .frame(width: 149, height: 114).padding(20)
                .accessibilityHidden(true)
        }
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
            .padding(16)
            .background(tint.opacity(hover == destination ? 0.17 : 0.07), in: RoundedRectangle(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).stroke(tint.opacity(hover == destination ? 0.75 : 0.26)) }
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
        .onHover { inside in
            if inside { hover = destination }
            else if hover == destination { hover = nil }
        }
    }
}

/// A line drawing behind the sample, mirrored around the spine.
private struct BookIllustration: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for side: CGFloat in [-1, 1] {
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: rect.midX + x * side, y: y)
            }
            for inset: CGFloat in [0, 6, 12] {
                path.move(to: point(0, 102))
                path.addQuadCurve(to: point(72 - inset, 94 - inset), control: point(24, 86 - inset))
                path.addLine(to: point(72 - inset, 40 - inset))
            }
            path.addQuadCurve(to: point(0, 49), control: point(27, 25))
            for row: CGFloat in [0, 9, 18] {
                path.move(to: point(13, 54 + row))
                path.addQuadCurve(to: point(48, 44 + row), control: point(30, 44 + row))
            }
            path.move(to: point(0, 5))
            path.addQuadCurve(to: point(12, 19), control: point(1, 18))
            path.addQuadCurve(to: point(0, 33), control: point(1, 20))
        }
        path.move(to: CGPoint(x: rect.midX, y: 49))
        path.addLine(to: CGPoint(x: rect.midX, y: 102))
        return path
    }
}
