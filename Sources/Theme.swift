import SwiftUI

enum T {
    static let bg = Color(red: 0.957, green: 0.961, blue: 0.969)
    static let card = Color.white
    static let red = Color(red: 0.835, green: 0.176, blue: 0.196)
    static let redDark = Color(red: 0.62, green: 0.086, blue: 0.114)
    static let redLight = Color(red: 0.937, green: 0.325, blue: 0.314)
    static let blue = Color(red: 0.106, green: 0.412, blue: 0.851)
    static let blueDark = Color(red: 0.055, green: 0.271, blue: 0.62)
    static let blueLight = Color(red: 0.278, green: 0.588, blue: 0.961)
    static let ink = Color(red: 0.098, green: 0.11, blue: 0.137)
    static let sub = Color(red: 0.47, green: 0.5, blue: 0.55)
    static let faint = Color(red: 0.68, green: 0.71, blue: 0.75)
    static let line = Color(red: 0.902, green: 0.914, blue: 0.933)
    static let gold = Color(red: 0.878, green: 0.639, blue: 0.149)
    static let green = Color(red: 0.129, green: 0.639, blue: 0.353)
    static let softRed = Color(red: 0.996, green: 0.937, blue: 0.937)
    static let softBlue = Color(red: 0.933, green: 0.953, blue: 0.996)
}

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
            // 高光
            Circle()
                .fill(Color.white.opacity(0.30))
                .frame(width: size * 0.30, height: size * 0.30)
                .offset(x: -size * 0.18, y: -size * 0.20)
                .blur(radius: size * 0.05)
            Text(String(format: "%02d", n))
                .font(.system(size: size * 0.40, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: Color.black.opacity(0.16), radius: 1, x: 0, y: 1)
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
            let size = min(maxSize, max(24, (geo.size.width - spacing * 6) / 7))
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
            .shadow(color: Color.black.opacity(0.045), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func cardStyle(radius: CGFloat = 18) -> some View {
        modifier(CardBackground(radius: radius))
    }
}

/// 金额格式化：1234567 -> 123.46 万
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

/// 期号显示：2026142 -> 2026 年第 142 期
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
            .font(.system(size: 13, weight: .semibold))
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
