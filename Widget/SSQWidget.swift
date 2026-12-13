import WidgetKit
import SwiftUI

// MARK: - 数据

struct DrawEntry: TimelineEntry {
    let date: Date
    let draw: Draw?
}

struct SSQProvider: TimelineProvider {
    func placeholder(in context: Context) -> DrawEntry {
        DrawEntry(date: Date(), draw: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (DrawEntry) -> Void) {
        Task {
            let d = try? await Api.fetch(limit: 5)
            completion(DrawEntry(date: Date(), draw: d?.first))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DrawEntry>) -> Void) {
        Task {
            let d = try? await Api.fetch(limit: 5)
            let entry = DrawEntry(date: Date(), draw: d?.first)

            // 30 分钟刷一次；开奖日 21:16 额外刷一次
            let now = Date()
            var next = now.addingTimeInterval(30 * 60)
            let cal = DrawSchedule.shanghai
            if let nine = cal.date(bySettingHour: 21, minute: 16, second: 0, of: now), nine > now {
                let weekdays = [1, 3, 5]
                let wd = cal.component(.weekday, from: now)
                if weekdays.contains(wd) && nine < next { next = nine }
            }
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

// MARK: - 视图

struct SSQWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: DrawEntry

    private var draw: Draw? { entry.draw }

    var body: some View {
        Group {
            if let d = draw {
                switch family {
                case .systemMedium:
                    medium(d)
                default:
                    small(d)
                }
            } else {
                VStack(spacing: 6) {
                    Text("双色球")
                        .font(.system(size: 13, weight: .bold))
                    Text("暂无数据")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(12)
        .widgetBackground(Color(hex: 0xFFFFFF))
    }

    private func small(_ d: Draw) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 4) {
                Text("第 \(d.code) 期")
                    .font(.system(size: 10.5, weight: .bold))
                Spacer(minLength: 0)
                Text(d.weekday.isEmpty ? "" : "周\(d.weekday)")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 3) {
                ForEach(Array(d.reds.enumerated()), id: \.offset) { item in
                    MiniBall(n: item.element, blue: false)
                }
                MiniBall(n: d.blueNum, blue: true)
            }

            Spacer(minLength: 0)

            Text(d.dateText)
                .font(.system(size: 9))
                .foregroundColor(.secondary)

            Text(countdownText())
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(Color(hex: 0xD52D32))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func medium(_ d: Draw) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    Text("第 \(d.code) 期")
                        .font(.system(size: 12, weight: .bold))
                    Text(d.dateLine)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                HStack(spacing: 4) {
                    ForEach(Array(d.reds.enumerated()), id: \.offset) { item in
                        MiniBall(n: item.element, blue: false, size: 25)
                    }
                    MiniBall(n: d.blueNum, blue: true, size: 25)
                }
                Spacer(minLength: 0)
                Text("数据来自福彩官方")
                    .font(.system(size: 8.5))
                    .foregroundColor(.secondary)
            }

            VStack(alignment: .trailing, spacing: 6) {
                Text("下期开奖")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text(countdownText())
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color(hex: 0xD52D32))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Spacer(minLength: 0)
                Text("奖池 " + moneyText(d.poolMoney))
                    .font(.system(size: 10, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: 88)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func countdownText() -> String {
        let next = DrawSchedule.nextDraw()
        let secs = max(0, Int(next.timeIntervalSinceNow))
        let days = secs / 86400
        let hours = (secs % 86400) / 3600
        let minutes = (secs % 3600) / 60
        if days > 0 { return "还有 \(days) 天 \(hours) 小时" }
        return String(format: "还有 %02d:%02d", hours, minutes)
    }
}

struct MiniBall: View {
    let n: Int
    let blue: Bool
    var size: CGFloat = 18

    var body: some View {
        Text(String(format: "%02d", n))
            .font(.system(size: size * 0.44, weight: .heavy, design: .rounded))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background(
                Circle().fill(
                    blue
                        ? LinearGradient(colors: [Color(hex: 0x4796F5), Color(hex: 0x1B69D9)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        : LinearGradient(colors: [Color(hex: 0xEF5350), Color(hex: 0xD52D32)], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
            )
    }
}

extension View {
    @ViewBuilder
    func widgetBackground(_ color: Color) -> some View {
        if #available(iOS 17.0, *) {
            containerBackground(for: .widget) { color }
        } else {
            background(color)
        }
    }
}

// MARK: - 入口

struct SSQLatestWidget: Widget {
    let kind: String = "SSQLatestWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SSQProvider()) { entry in
            SSQWidgetView(entry: entry)
        }
        .configurationDisplayName("双色球最新开奖")
        .description("不用打开 App，直接看最新一期号码和开奖倒计时。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct SSQWidgetBundle: WidgetBundle {
    var body: some Widget {
        SSQLatestWidget()
    }
}
