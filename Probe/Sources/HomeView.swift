import SwiftUI

/// The example is bundled copy. Switching sections never starts a capture or request.
struct HomeView: View {
    enum Destination { case notebook, result, settings, diagnostics, help, refresh }
    final class Status: ObservableObject {
        @Published var capture = HomeCaptureStatus()
    }
    @ObservedObject var status: Status
    let open: (Destination) -> Void
    @State var reading = HomeReading()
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
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 18) {
                Image(systemName: "book.closed.fill").font(.title2).foregroundStyle(accent)
                Text("SelectEnglish").font(.system(size: 21, weight: .bold, design: .serif))
                Spacer()
                Button { open(.diagnostics) } label: { Label("取词诊断", systemImage: "waveform.path.ecg") }
                Button { open(.settings) } label: { Label("AI 设置", systemImage: "gearshape") }
            }.buttonStyle(.plain)
            GeometryReader { geometry in
                example(showBook: geometry.size.width >= 720)
            }.frame(height: 222)
            HStack(spacing: 0) {
                shortcut("我的收藏", "浏览、搜索与复习", "bookmark.fill", accent, .notebook)
                Divider().frame(height: 78)
                shortcut("显示翻译", "打开取词浮窗", "text.bubble.fill", ink, .result)
                Divider().frame(height: 78)
                shortcut("取词指南", "重按或按 ⌃⌥⌘T", "hand.tap.fill", accent, .help)
            }
            Divider()
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 14) {
                    indicator("辅助功能", status.capture.access)
                    indicator("输入监控", status.capture.input)
                    indicator("重按监听", status.capture.pressure)
                    indicator("⌃⌥⌘T", status.capture.shortcut)
                    Spacer()
                    Button("刷新状态") { open(.refresh) }.buttonStyle(.plain).foregroundStyle(accent)
                }
                if let advice = status.capture.advice {
                    Button { open(.diagnostics) } label: {
                        HStack(spacing: 5) {
                            Text(advice)
                            Text("查看诊断 ↗").underline()
                        }
                    }.buttonStyle(.plain).foregroundStyle(accent)
                } else {
                    Text("在其他应用选中英文，重按或按 ⌃⌥⌘T。已配置 AI 时自动分析短选文，长文发送前需确认。")
                        .foregroundStyle(ink.opacity(0.8))
                }
            }.font(.system(size: 12))
        }
        .padding(30)
        .frame(minWidth: 640, maxWidth: .infinity, minHeight: 520, maxHeight: .infinity)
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

    private func pageButton(forward: Bool) -> some View {
        Button { reading.turn(forward: forward) } label: {
            Image(systemName: forward ? "arrow.right" : "arrow.left")
                .frame(width: 30, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(forward ? "下一句" : "上一句")
        .keyboardShortcut(forward ? .rightArrow : .leftArrow, modifiers: .command)
        .help(forward ? "下一句  ⌘→" : "上一句  ⌘←")
    }

    private func sentence(_ sample: HomeReading.Example) -> Text {
        let word = Text(sample.word).foregroundColor(reading.section == .phrase ? ink : accent)
        let phrase = Text(sample.phrase).foregroundColor(reading.section == .word ? ink : accent)
        return Text(sample.start) + word + Text(sample.middle) + phrase + Text(sample.end)
    }

    private func example(showBook: Bool) -> some View {
        let sample = reading.example
        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("READING NOTES").tracking(2).font(.system(size: 11, weight: .bold)).foregroundStyle(accent)
                Spacer()
                Text("本地例句").font(.caption)
                pageButton(forward: false)
                Text("\(reading.index + 1) / \(HomeReading.examples.count)").monospacedDigit()
                    .accessibilityLabel("第 \(reading.index + 1) 句，共 \(HomeReading.examples.count) 句")
                pageButton(forward: true)
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 18) {
                    sentence(sample)
                        .font(.system(size: 36, weight: .medium, design: .serif))
                        .lineLimit(1).minimumScaleFactor(0.72)
                        .frame(height: 46)
                        .accessibilityLabel(sample.sentence)
                    HStack(spacing: 20) {
                        ForEach(HomeReading.Section.allCases, id: \.self) { index in
                            Button { reading.section = index } label: {
                                Text(index.rawValue)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(reading.section == index ? accent : ink)
                                    .padding(.vertical, 6)
                                    .overlay(alignment: .bottom) { if reading.section == index { Rectangle().fill(accent).frame(height: 2) } }
                            }.buttonStyle(.plain).accessibilityAddTraits(reading.section == index ? .isSelected : [])
                        }
                    }
                    Text(reading.explanation)
                        .font(.system(size: 17)).foregroundStyle(ink).textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if showBook {
                    BookIllustration().stroke(accent.opacity(0.75), lineWidth: 1.4)
                        .frame(width: 149, height: 114)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.vertical, 22)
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
