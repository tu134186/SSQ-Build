import SwiftUI

// MARK: - 外观（深色 / 浅色）

enum T {
    /// 是否深色（设置里手动切换）
    static var dark: Bool {
        UserDefaults.standard.bool(forKey: "dark_mode")
    }

    static var bg: Color { dark ? Color(hex: 0x14161A) : Color(hex: 0xF4F5F7) }
    static var card: Color { dark ? Color(hex: 0x1E2127) : Color(hex: 0xFFFFFF) }
    static var ink: Color { dark ? Color(hex: 0xEDEFF3) : Color(hex: 0x191C23) }
    static var sub: Color { dark ? Color(hex: 0x9AA2AE) : Color(hex: 0x787F8C) }
    static var faint: Color { dark ? Color(hex: 0x6E7683) : Color(hex: 0xADB3BD) }
    static var line: Color { dark ? Color(hex: 0x2F343D) : Color(hex: 0xE6E9EE) }
    static var softRed: Color { dark ? Color(hex: 0x3A2023) : Color(hex: 0xFEF0F0) }
    static var softBlue: Color { dark ? Color(hex: 0x1D2A42) : Color(hex: 0xEFF4FE) }
    static var shadowColor: Color { dark ? Color.black.opacity(0.35) : Color.black.opacity(0.045) }
    static var barBg: Color { dark ? Color(hex: 0x1A1D22) : Color(hex: 0xFFFFFF) }

    // 品牌色（深浅色都用同一套）
    static let red = Color(red: 0.835, green: 0.176, blue: 0.196)
    static let redDark = Color(red: 0.62, green: 0.086, blue: 0.114)
    static let redLight = Color(red: 0.937, green: 0.325, blue: 0.314)
    static let blue = Color(red: 0.106, green: 0.412, blue: 0.851)
    static let blueDark = Color(red: 0.055, green: 0.271, blue: 0.62)
    static let blueLight = Color(red: 0.278, green: 0.588, blue: 0.961)
    static let gold = Color(red: 0.878, green: 0.639, blue: 0.149)
    static let green = Color(red: 0.129, green: 0.639, blue: 0.353)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

// MARK: - 字号缩放（设置里的 小/标准/大）

enum UI {
    static var scale: CGFloat {
        let v = UserDefaults.standard.double(forKey: "font_scale")
        return v > 0 ? CGFloat(v) : 1.0
    }
}

/// 所有文字都走这里，切换字号时整体缩放
func F(_ size: CGFloat, _ weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
    .system(size: size * UI.scale, weight: weight, design: design)
}

// MARK: - 组件

/// 一颗号码球
struct Ball: View {
    let n: Int
    let isBlue: Bool
    var size: CGFloat = 38

    private var colors: [Color] {
        if isBlue {
            return [T.blueLight, T.blue, T.blueDark]
        }
        return [T.redLight, T.red, T.redDark]
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(gradient: Gradient(colors: colors),
                                     startPoint: .topLeading,
                                     endPoint: .bottomTrailing))
            Circle()
                .strokeBorder(Color.white.opacity(0.35), lineWidth: max(1, size * 0.03))
            Circle()
                .fill(Color.white.opacity(0.30))
                .frame(width: size * 0.30, height: size * 0.30)
                .offset(x: -size * 0.18, y: -size * 0.20)
                .blur(radius: size * 0.05)
            Text(String(format: "%02d", n))
                .font(.system(size: size * 0.40, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: Color.black.opacity(0.16), radius: 1, x: 0, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(width: size, height: size)
        .shadow(color: (isBlue ? T.blue : T.red).opacity(0.30), radius: size * 0.14, x: 0, y: size * 0.08)
    }
}

/// 一行号码（6 红 + 1 蓝），宽度自适应
struct BallsRow: View {
    let reds: [Int]
    let blue: Int
    var spacing: CGFloat = 7
    var maxSize: CGFloat = 44

    var body: some View {
        GeometryReader { geo in
            let size = min(maxSize, max(22, (geo.size.width - spacing * 6) / 7))
            HStack(spacing: spacing) {
                ForEach(Array(reds.enumerated()), id: \.offset) { item in
                    Ball(n: item.element, isBlue: false, size: size)
                }
                Ball(n: blue, isBlue: true, size: size)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(height: maxSize)
    }
}

struct CardBackground: ViewModifier {
    var radius: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .background(T.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(T.line, lineWidth: 1)
            )
            .shadow(color: T.shadowColor, radius: 10, x: 0, y: 4)
    }
}

extension View {
    func cardStyle(radius: CGFloat = 18) -> some View {
        modifier(CardBackground(radius: radius))
    }
}

func moneyText(_ v: Int) -> String {
    if v <= 0 { return "--" }
    if v >= 100_000_000 {
        return String(format: "%.2f 亿", Double(v) / 100_000_000.0)
    }
    if v >= 10_000 {
        return String(format: "%.1f 万", Double(v) / 10_000.0)
    }
    return "\(v) 元"
}

func moneyFull(_ v: Int) -> String {
    if v <= 0 { return "--" }
    let f = NumberFormatter()
    f.numberStyle = .decimal
    return (f.string(from: NSNumber(value: v)) ?? "\(v)") + " 元"
}

func issueText(_ code: String) -> String {
    if code.count >= 7 {
        let year = String(code.prefix(4))
        let num = String(code.dropFirst(4))
        return "\(year) 年第 \(num) 期"
    }
    return "第 \(code) 期"
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(F(13, .semibold))
            .foregroundColor(T.faint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.bottom, -4)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

// MARK: - 小组件用的数据快照

enum WidgetBridge {
    static let suite = UserDefaults(suiteName: "group.com.tu.ssq") ?? .standard
}
