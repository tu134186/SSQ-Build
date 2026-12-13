import SwiftUI
import UIKit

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

                    if store.hasMoreHistory {
                        Button {
                            Task { await store.loadMore() }
                        } label: {
                            HStack(spacing: 6) {
                                if store.loadingMore {
                                    ProgressView().scaleEffect(0.7)
                                }
                                Text(store.loadingMore ? "正在加载…" : "加载更早的 100 期")
                                    .font(F(13, .semibold))
                            }
                            .foregroundColor(T.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(T.card))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(T.line, lineWidth: 1)
                            )
                        }
                        .buttonStyle(PressableStyle())
                        .disabled(store.loadingMore)
                        .padding(.top, 2)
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
                    .font(F(13.5, .bold))
                    .foregroundColor(T.ink)
                if isLatest {
                    Text("最新")
                        .font(F(9, .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(T.red))
                }
                if let b = hitBadge {
                    Text(b)
                        .font(F(9, .bold))
                        .foregroundColor(T.gold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(T.gold.opacity(0.14)))
                }
                Spacer()
                Text(draw.shortDateLine)
                    .font(F(11.5, .medium))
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
    @State private var shareImage: UIImage?
    @State private var showShare = false
    @State private var showFail = false

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text("开奖详情")
                        .font(F(17, .bold))
                        .foregroundColor(T.ink)
                    Spacer()
                    Button {
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(F(24))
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
                                .font(F(15, .bold))
                                .foregroundColor(T.ink)
                            Text("开奖日期 " + draw.dateLine)
                                .font(F(11.5))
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
                                    .font(F(14, .bold))
                                    .foregroundColor(T.ink)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 15)
                            .padding(.bottom, 4)

                            ForEach((draw.prizegrades ?? []).filter { $0.type >= 1 && $0.type <= 6 }) { p in
                                HStack(spacing: 8) {
                                    Text(p.levelName)
                                        .font(F(13, .semibold))
                                        .foregroundColor(p.type <= 2 ? T.red : T.ink)
                                        .frame(width: 58, alignment: .leading)
                                    Text("\(p.num) 注")
                                        .font(F(12))
                                        .foregroundColor(T.sub)
                                    Spacer()
                                    Text(p.money > 0 ? moneyText(p.money) : "--")
                                        .font(F(13, .bold, design: .rounded))
                                        .foregroundColor(p.type <= 2 ? T.red : T.ink)
                                    Text("/注")
                                        .font(F(10))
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
                                    .font(F(13))
                                    .foregroundColor(T.red)
                                Text("一等奖分布：\(content)")
                                    .font(F(12.5))
                                    .foregroundColor(T.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer()
                            }
                            .padding(14)
                            .cardStyle()
                        }

                        MyTicketHits(draw: draw)

                        Text("数据来源：中国福利彩票发行管理中心")
                            .font(F(11))
                            .foregroundColor(T.faint)
                            .padding(.top, 2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 26)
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

    private func sharePoster() {
        if #available(iOS 16.0, *) {
            let poster = DrawPoster(draw: draw).frame(width: 340)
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

    private func statBlock(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(F(11))
                .foregroundColor(T.faint)
            Text(value)
                .font(F(14, .bold, design: .rounded))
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
                            .font(F(14, .bold))
                            .foregroundColor(T.ink)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 15)
                    .padding(.bottom, 8)

                    ForEach(Array(hits.prefix(8).enumerated()), id: \.offset) { item in
                        HStack(spacing: 6) {
                            Text(item.element.0.reds.map { String(format: "%02d", $0) }.joined(separator: " "))
                                .font(F(12, .semibold, design: .rounded))
                                .foregroundColor(T.ink)
                            Text("+ " + String(format: "%02d", item.element.0.blue))
                                .font(F(12, .semibold, design: .rounded))
                                .foregroundColor(T.blue)
                            Spacer()
                            Text(item.element.1.summary)
                                .font(F(11.5, .semibold))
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


/// 开奖海报
struct DrawPoster: View {
    let draw: Draw

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("双色球")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                Text("第 \(draw.code) 期")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
            }

            Text(draw.dateLine)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.65))

            HStack(spacing: 6) {
                ForEach(Array(draw.reds.enumerated()), id: \.offset) { item in
                    Ball(n: item.element, isBlue: false, size: 36)
                }
                Ball(n: draw.blueNum, isBlue: true, size: 36)
            }
            .padding(.vertical, 4)

            HStack(spacing: 0) {
                stat("奖池", moneyText(draw.poolMoney))
                stat("销量", moneyText(draw.salesMoney))
                stat("一等奖", draw.prize(level: 1).map { "\($0.num) 注" } ?? "--")
            }

            Text("数据来自中国福利彩票 · 仅供参考")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.5))
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xC62828), Color(hex: 0x6E0D11)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5))
                .foregroundColor(.white.opacity(0.6))
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
