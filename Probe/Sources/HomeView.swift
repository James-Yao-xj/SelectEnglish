import SwiftUI

/// The example is bundled copy. Switching sections never starts a capture or request.
struct HomeView: View {
    enum Destination { case notebook, result, settings, diagnostics, help, refresh }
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
    @Environment(\.colorScheme) private var scheme
    private var ink: Color {
        scheme == .dark ? Color(red: 0.88, green: 0.91, blue: 0.99) : Color(red: 0.11, green: 0.16, blue: 0.29)
    }
    private var accent: Color {
        scheme == .dark ? Color(red: 1, green: 0.57, blue: 0.44) : Color(red: 0.75, green: 0.22, blue: 0.12)
    }
    private var paper: Color {
        scheme == .dark ? Color(red: 0.09, green: 0.1, blue: 0.14) : Color(red: 0.99, green: 0.98, blue: 0.96)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 18) {
                Image(systemName: "book.closed.fill").font(.title2).foregroundStyle(accent)
                Text("SelectEnglish").font(.system(size: 21, weight: .bold, design: .serif))
                Spacer()
                Button { open(.diagnostics) } label: { Label("取词诊断", systemImage: "waveform.path.ecg") }
                Button { open(.settings) } label: { Label("AI 设置", systemImage: "gearshape") }
            }.buttonStyle(.plain)
            example
            HStack(spacing: 0) {
                shortcut("我的收藏", "浏览、搜索与复习", "bookmark.fill", accent, .notebook)
                Divider().frame(height: 78)
                shortcut("显示翻译", "打开取词浮窗", "text.bubble.fill", ink, .result)
                Divider().frame(height: 78)
                shortcut("取词指南", "重按或按 ⌃⌥⌘T", "hand.tap.fill", accent, .help)
            }
            Divider()
            HStack(spacing: 16) {
                indicator("辅助功能", status.access)
                indicator("重按监听", status.pressure)
                indicator("⌃⌥⌘T", status.shortcut)
                Spacer()
                Button("刷新状态") { open(.refresh) }.buttonStyle(.plain).foregroundStyle(accent)
            }
        }
        .padding(30)
        .frame(minWidth: 720, maxWidth: .infinity, minHeight: 500, maxHeight: .infinity)
        .foregroundStyle(ink)
        .background(paper)
    }

    private func indicator(_ name: String, _ enabled: Bool) -> some View {
        Label {
            Text(name + (enabled ? " 已启用" : " 未启用"))
        } icon: {
            Image(systemName: enabled ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(enabled ? ink : accent)
        }.foregroundStyle(ink.opacity(0.76))
    }

    private var example: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("READING NOTES").tracking(2).font(.system(size: 11, weight: .bold)).foregroundStyle(accent)
                Spacer()
                Text("本地示例").font(.caption).foregroundStyle(ink.opacity(0.8))
            }
            (Text("A little ").foregroundColor(ink) + Text("curiosity").foregroundColor(section == .phrase ? ink : accent)
                + Text(" can ").foregroundColor(ink) + Text("open doors").foregroundColor(section == .word ? ink : accent)
                + Text(".").foregroundColor(ink))
                .font(.system(size: 36, weight: .medium, design: .serif))
            HStack(spacing: 20) {
                ForEach(Section.allCases, id: \.self) { index in
                    Button { section = index } label: {
                        Text(index.rawValue)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(section == index ? accent : ink)
                            .padding(.vertical, 6)
                            .overlay(alignment: .bottom) { if section == index { Rectangle().fill(accent).frame(height: 2) } }
                    }.buttonStyle(.plain).accessibilityAddTraits(section == index ? .isSelected : [])
                }
            }
            Text(section.explanation)
                .font(.system(size: 17)).foregroundStyle(ink).textSelection(.enabled)
        }
        .padding(.vertical, 26)
        .background(alignment: .bottomTrailing) {
            BookIllustration().stroke(accent.opacity(0.7), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                .frame(width: 149, height: 114).padding(18)
                .accessibilityHidden(true)
        }
        .overlay(alignment: .top) { Rectangle().fill(ink).frame(height: 2) }
        .overlay(alignment: .bottom) { Divider() }
    }

    private func shortcut(_ title: String, _ subtitle: String, _ symbol: String,
                          _ tint: Color, _ destination: Destination) -> some View {
        Button { open(destination) } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Image(systemName: symbol).foregroundStyle(tint).font(.title2)
                    Spacer()
                    Image(systemName: "arrow.up.right").foregroundStyle(ink.opacity(0.76))
                }
                Text(title).font(.headline)
                Text(subtitle).foregroundStyle(ink.opacity(0.76))
            }
            .padding(16)
            .background(hover == destination ? tint.opacity(0.09) : Color.clear)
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
