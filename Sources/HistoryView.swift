import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var store: Store
    @State private var selected: Draw?

    var body: some View {
        VStack(spacing: 0) {
            PageHeader("历史开奖", subtitle: store.draws.isEmpty ? "还没有数据" : "最近 \(store.draws.count) 期") {
                RefreshButton()
            }

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 8) {
                    if let err = store.errorText {
                        ErrorBar(text: err)
                    }
                    if store.draws.isEmpty {
                        LoadingCard()
                    }
                    ForEach(store.draws) { d in
                        Button {
                            selected = d
                        } label: {
                            HistoryRow(draw: d, isLatest: d.id == store.latest?.id)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
        }
        .sheet(item: $selected) { d in
            DrawDetailView(draw: d)
        }
    }
}

struct HistoryRow: View {
    let draw: Draw
    let isLatest: Bool
    @EnvironmentObject var store: Store

    private var hitBadge: String? {
        guard isLatest, !store.tickets.isEmpty else { return nil }
        let s = store.summary
        guard s.totalWinner > 0 else { return nil }
        return "中 \(s.totalWinner) 注"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text("第 \(draw.code) 期")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(T.ink)
                if isLatest {
                    Text("最新")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(T.red))
                }
                if let b = hitBadge {
                    Text(b)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(T.gold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(T.gold.opacity(0.14)))
                }
                Spacer()
                Text(draw.shortDateLine)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(T.sub)
            }

            HStack(spacing: 5) {
                ForEach(Array(draw.reds.enumerated()), id: \.offset) { item in
                    Ball(n: item.element, isBlue: false, size: 27)
                }
                Ball(n: draw.blueNum, isBlue: true, size: 27)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .cardStyle(radius: 15)
    }
}

struct DrawDetailView: View {
    let draw: Draw
    @EnvironmentObject var store: Store
    @Environment(\.presentationMode) private var presentationMode

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text("开奖详情")
                        .font(.system(size: 17, weight: .bold))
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
                        VStack(spacing: 12) {
                            Text("第 \(draw.code) 期")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(T.ink)
                            Text("开奖日期 " + draw.dateLine)
                                .font(.system(size: 11.5))
                                .foregroundColor(T.sub)

                            BallsRow(reds: draw.reds, blue: draw.blueNum, spacing: 8, maxSize: 44)
                                .padding(.horizontal, 6)
                                .padding(.top, 4)

                            HStack(spacing: 0) {
                                statBlock("奖池滚存", moneyText(draw.poolMoney))
                                Rectangle().fill(T.line).frame(width: 1, height: 24)
                                statBlock("本期销量", moneyText(draw.salesMoney))
                            }
                            .padding(.top, 4)
                        }
                        .padding(16)
                        .cardStyle()

                        VStack(spacing: 0) {
                            HStack {
                                Text("各奖项")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(T.ink)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 15)
                            .padding(.bottom, 4)

                            ForEach((draw.prizegrades ?? []).filter { $0.type >= 1 && $0.type <= 6 }) { p in
                                HStack(spacing: 8) {
                                    Text(p.levelName)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(p.type <= 2 ? T.red : T.ink)
                                        .frame(width: 58, alignment: .leading)
                                    Text("\(p.num) 注")
                                        .font(.system(size: 12))
                                        .foregroundColor(T.sub)
                                    Spacer()
                                    Text(p.money > 0 ? moneyText(p.money) : "--")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(p.type <= 2 ? T.red : T.ink)
                                    Text("/注")
                                        .font(.system(size: 10))
                                        .foregroundColor(T.faint)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                            }

                            Spacer().frame(height: 14)
                        }
                        .cardStyle()

                        if let content = draw.content, !content.isEmpty {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "mappin.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundColor(T.red)
                                Text("一等奖分布：\(content)")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(T.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer()
                            }
                            .padding(14)
                            .cardStyle()
                        }

                        MyTicketHits(draw: draw)

                        Text("数据来源：中国福利彩票发行管理中心")
                            .font(.system(size: 11))
                            .foregroundColor(T.faint)
                            .padding(.top, 2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 26)
                }
            }
        }
    }

    private func statBlock(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 11))
                .foregroundColor(T.faint)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(T.ink)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 详情页里展示我的号码在这一期的情况（只在看最新一期时有意义）
struct MyTicketHits: View {
    let draw: Draw
    @EnvironmentObject var store: Store

    private var hits: [(Ticket, HitInfo)] {
        store.tickets.map { ($0, Judge.hit(ticket: $0, draw: draw)) }
    }

    var body: some View {
        Group {
            if !hits.isEmpty {
                VStack(spacing: 0) {
                    HStack {
                        Text("我的号码在这一期")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(T.ink)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 15)
                    .padding(.bottom, 8)

                    ForEach(Array(hits.prefix(8).enumerated()), id: \.offset) { item in
                        HStack(spacing: 6) {
                            Text(item.element.0.reds.map { String(format: "%02d", $0) }.joined(separator: " "))
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(T.ink)
                            Text("+ " + String(format: "%02d", item.element.0.blue))
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(T.blue)
                            Spacer()
                            Text(item.element.1.summary)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(item.element.1.isWinner ? T.gold : T.faint)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                    }
                    Spacer().frame(height: 14)
                }
                .cardStyle()
            }
        }
    }
}
