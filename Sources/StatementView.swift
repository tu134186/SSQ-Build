import SwiftUI
import UIKit

/// 年度账单 + 中奖记录
struct StatementView: View {
    @EnvironmentObject var store: Store
    @Environment(\.presentationMode) private var presentationMode
    @State private var shareImage: UIImage?
    @State private var showShare = false
    @State private var showFail = false

    private var wins: [(Ticket, WinRecord)] { store.winTimeline }

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text("账单")
                        .font(F(17, .bold))
                        .foregroundColor(T.ink)
                    Spacer()
                    Button {
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(T.faint)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 8)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        yearlyCard
                        timelineCard
                        Text("只统计 App 里记录的号码，不含没记的。\n彩票有风险，量力而行。")
                            .font(F(10.5))
                            .foregroundColor(T.faint)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
            }
        }
        .sheet(isPresented: $showShare) {
            if let img = shareImage {
                ActivityView(items: [img])
            }
        }
        .alert("图片没生成出来", isPresented: $showFail) {
            Button("好", role: .cancel) {}
        } message: {
            Text("你直接截屏也可以，或者再点一次试试。")
        }
    }

    private var yearlyCard: some View {
        let y = store.yearly
        return VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(String(y.year)) 年度账单")
                        .font(F(15, .bold))
                        .foregroundColor(T.ink)
                    Text("按 App 里记录的号码统计")
                        .font(F(10.5))
                        .foregroundColor(T.sub)
                }
                Spacer()
                Button {
                    sharePoster()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))
                        Text("生成图片")
                            .font(F(11.5, .semibold))
                    }
                    .foregroundColor(T.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(T.softRed))
                }
                .buttonStyle(PressableStyle())
            }

            HStack(spacing: 0) {
                block("投入", "\(y.cost) 元", T.ink)
                Rectangle().fill(T.line).frame(width: 1, height: 30)
                block("中奖", "\(y.won) 元", y.won > 0 ? T.gold : T.ink)
                Rectangle().fill(T.line).frame(width: 1, height: 30)
                block(y.profit >= 0 ? "盈亏" : "亏损",
                      (y.profit >= 0 ? "+" : "") + "\(y.profit) 元",
                      y.profit > 0 ? T.green : (y.profit < 0 ? T.red : T.ink))
            }

            HStack(spacing: 6) {
                Image(systemName: "ticket.fill")
                    .font(.system(size: 10))
                Text("共 \(y.tickets) 注 · 中奖 \(y.wins) 次")
                    .font(F(11))
            }
            .foregroundColor(T.faint)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .cardStyle()
    }

    private func block(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(F(10.5))
                .foregroundColor(T.faint)
            Text(value)
                .font(F(15, .bold, design: .rounded))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private var timelineCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("中奖记录")
                    .font(F(14, .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Text(wins.isEmpty ? "" : "共 \(wins.count) 次")
                    .font(F(10.5))
                    .foregroundColor(T.faint)
            }
            .padding(.horizontal, 16)
            .padding(.top, 15)
            .padding(.bottom, 6)

            if wins.isEmpty {
                VStack(spacing: 8) {
                    Text("还没有中奖记录")
                        .font(F(13, .semibold))
                        .foregroundColor(T.sub)
                    Text("记的号码中奖后，这里会出现每一期的记录和兑奖倒计时")
                        .font(F(11))
                        .foregroundColor(T.faint)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else {
                ForEach(Array(wins.prefix(50).enumerated()), id: \.offset) { item in
                    winRow(ticket: item.element.0, rec: item.element.1)
                    if item.offset != min(wins.count, 50) - 1 {
                        Rectangle().fill(T.line).frame(height: 1).padding(.leading, 16)
                    }
                }
                Spacer().frame(height: 10)
            }
        }
        .cardStyle()
    }

    private func winRow(ticket: Ticket, rec: WinRecord) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("第 \(rec.code) 期")
                    .font(F(13, .semibold, design: .rounded))
                    .foregroundColor(T.ink)
                Text(dateText(rec.date))
                    .font(F(10.5))
                    .foregroundColor(T.faint)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text("+\(rec.money) 元")
                    .font(F(13.5, .bold, design: .rounded))
                    .foregroundColor(T.gold)
                Text(statusText(rec))
                    .font(F(10))
                    .foregroundColor(statusColor(rec))
            }

            if !rec.claimed && !rec.expired {
                Button {
                    store.markClaimed(ticketID: ticket.id, code: rec.code)
                } label: {
                    Text("已兑")
                        .font(F(11, .semibold))
                        .foregroundColor(T.red)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(T.softRed))
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    private func statusText(_ r: WinRecord) -> String {
        if r.claimed { return "已兑奖" }
        if r.expired { return "已过兑奖期" }
        return "还剩 \(r.daysLeft) 天"
    }

    private func statusColor(_ r: WinRecord) -> Color {
        if r.claimed { return T.green }
        if r.expired { return T.faint }
        return r.daysLeft <= 7 ? T.red : T.sub
    }

    private func dateText(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    private func sharePoster() {
        if #available(iOS 16.0, *) {
            let y = store.yearly
            let poster = YearPoster(year: y.year, cost: y.cost, won: y.won, tickets: y.tickets, wins: y.wins)
                .frame(width: 340)
            let renderer = ImageRenderer(content: poster)
            renderer.scale = 3
            if let img = renderer.uiImage {
                shareImage = img
                showShare = true
                return
            }
        }
        showFail = true
    }
}

/// 生成分享图片用的卡片
struct YearPoster: View {
    let year: Int
    let cost: Int
    let won: Int
    let tickets: Int
    let wins: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("双色球")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                Text("\(String(year))")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
            }

            Text("我的年度战绩")
                .font(.system(size: 26, weight: .heavy))
                .foregroundColor(.white)

            HStack(spacing: 0) {
                stat("投入", "\(cost)", "元")
                stat("中奖", "\(won)", "元")
                stat(won - cost >= 0 ? "盈亏" : "亏损", "\(abs(won - cost))", "元")
            }
            .padding(.top, 4)

            HStack(spacing: 6) {
                Text("\(tickets) 注")
                Text("·")
                Text("中奖 \(wins) 次")
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white.opacity(0.8))

            Text("彩票有风险，量力而行")
                .font(.system(size: 9.5))
                .foregroundColor(.white.opacity(0.55))
                .padding(.top, 2)
        }
        .padding(22)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xC62828), Color(hex: 0x7A0E12)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func stat(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10.5))
                .foregroundColor(.white.opacity(0.7))
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text(unit)
                    .font(.system(size: 9.5))
                    .foregroundColor(.white.opacity(0.75))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
