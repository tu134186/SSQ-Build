import SwiftUI

struct LatestView: View {
    @EnvironmentObject var store: Store
    @State private var showSettings = false

    private var subtitle: String {
        if let d = store.latest {
            return "最新一期 · 第 \(d.code) 期"
        }
        return "最新开奖结果"
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader("双色球", subtitle: subtitle) {
                SettingsButton { showSettings = true }
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    if let d = store.latest {
                        DrawCard(draw: d)
                        if !store.pendingClaims.isEmpty {
                            PendingClaimBar()
                        }
                        CountdownCard(active: store.tab == .latest)
                        if store.shouldHaveNewDraw {
                            PendingBar()
                        }
                        if !store.tickets.isEmpty {
                            TicketSummaryCard()
                        }
                        PrizeCard(draw: d)
                    } else if store.loading {
                        LoadingCard()
                    } else {
                        EmptyCard()
                    }

                    if let err = store.errorText {
                        ErrorBar(text: err)
                    }

                    FooterNote()
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
            .refreshable {
                await store.refresh(force: true, manual: true)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(store)
        }
    }
}

struct SettingsButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape.fill")
                .font(F(15, .semibold))
                .foregroundColor(T.sub)
                .frame(width: 38, height: 38)
                .background(Circle().fill(T.card))
                .overlay(Circle().strokeBorder(T.line, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - 最新一期

struct DrawCard: View {
    let draw: Draw

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("第 \(draw.code) 期")
                        .font(F(17, .heavy))
                        .foregroundColor(T.ink)
                    Text(draw.dateLine)
                        .font(F(12, .medium))
                        .foregroundColor(T.sub)
                }
                Spacer()
                Text("已开奖")
                    .font(F(11, .bold))
                    .foregroundColor(T.red)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(T.softRed))
            }
            .padding(.horizontal, 16)
            .padding(.top, 15)

            BallsRow(reds: draw.reds, blue: draw.blueNum, spacing: 8, maxSize: 44)
                .padding(.horizontal, 12)
                .padding(.top, 16)
                .padding(.bottom, 16)

            Rectangle()
                .fill(T.line)
                .frame(height: 1)

            HStack(spacing: 0) {
                infoBlock(title: "奖池滚存", value: moneyText(draw.poolMoney))
                Rectangle().fill(T.line).frame(width: 1, height: 26)
                infoBlock(title: "本期销量", value: moneyText(draw.salesMoney))
            }
            .padding(.vertical, 12)
        }
        .cardStyle()
    }

    private func infoBlock(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(F(11, .medium))
                .foregroundColor(T.faint)
            Text(value)
                .font(F(14, .bold, design: .rounded))
                .foregroundColor(T.ink)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 待兑奖提醒

struct PendingClaimBar: View {
    @EnvironmentObject var store: Store

    var body: some View {
        Group {
            let list = store.pendingClaims
            if let first = list.first {
                Button {
                    store.tab = .tickets
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundColor(T.gold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("有 \(list.count) 注奖还没兑")
                                .font(F(13.5, .bold))
                                .foregroundColor(T.ink)
                            Text("最近一注 \(first.1.money) 元，还剩 \(first.1.daysLeft) 天")
                                .font(F(11))
                                .foregroundColor(T.sub)
                        }
                        Spacer(minLength: 4)
                        Text("去兑奖 ›")
                            .font(F(11.5, .semibold))
                            .foregroundColor(T.gold)
                    }
                    .padding(13)
                    .background(T.gold.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(T.gold.opacity(0.35), lineWidth: 1)
                    )
                }
                .buttonStyle(PressableStyle())
            }
        }
    }
}

// MARK: - 倒计时

struct CountdownCard: View {
    var active: Bool = true

    var body: some View {
        TimelineView(.periodic(from: Date(), by: active ? 1 : 30)) { ctx in
            content(now: ctx.date)
        }
        .cardStyle()
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if let range = Holiday.springBreakRange(around: now) {
            springBreak(range: range)
        } else {
            normal(now: now)
        }
    }

    private func springBreak(range: (Date, Date)) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 12))
                    .foregroundColor(T.gold)
                Text("春节期间休市")
                    .font(F(13, .semibold))
                    .foregroundColor(T.ink)
                Spacer()
                Text("\(Holiday.text(range.0)) - \(Holiday.text(range.1))")
                    .font(F(11))
                    .foregroundColor(T.sub)
            }
            Text("这段时间不开奖，正月初九开市。休市期间买票会在开市后第一期开奖。")
                .font(F(11.5))
                .foregroundColor(T.sub)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
    }

    private func normal(now: Date) -> some View {
        let next = DrawSchedule.nextDraw(after: now)
        let total = Int(max(0, next.timeIntervalSince(now)))
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        return VStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "clock.fill")
                    .font(F(11))
                    .foregroundColor(T.red)
                Text("距下期开奖")
                    .font(F(12.5, .semibold))
                    .foregroundColor(T.ink)
                Spacer()
                Text("\(DrawSchedule.dateTimeText(next)) \(DrawSchedule.weekdayName(next))")
                    .font(F(11.5, .medium))
                    .foregroundColor(T.sub)
            }

            HStack(spacing: 7) {
                if days > 0 {
                    TimeBox(value: "\(days)", unit: "天")
                }
                TimeBox(value: String(format: "%02d", hours), unit: "时")
                TimeBox(value: String(format: "%02d", minutes), unit: "分")
                TimeBox(value: String(format: "%02d", seconds), unit: "秒")
            }

            Text("双色球每周二、四、日 21:15 开奖")
                .font(F(10.5))
                .foregroundColor(T.faint)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
    }
}

struct TimeBox: View {
    let value: String
    let unit: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(F(20, .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(T.ink)
            Text(unit)
                .font(F(10, .medium))
                .foregroundColor(T.faint)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(T.bg))
    }
}

// MARK: - 开奖统计中提示

struct PendingBar: View {
    @EnvironmentObject var store: Store

    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
                .scaleEffect(0.7)
            VStack(alignment: .leading, spacing: 2) {
                Text("这一期正在统计中")
                    .font(F(13, .semibold))
                    .foregroundColor(T.ink)
                Text("刚开完奖，官方数据一般 1 分钟内发布，稍等一下")
                    .font(F(11))
                    .foregroundColor(T.sub)
            }
            Spacer()
            Button("刷新") {
                Task { await store.refresh() }
            }
            .font(F(12, .bold))
            .foregroundColor(T.red)
        }
        .padding(14)
        .background(T.softRed)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - 我的号码摘要

struct TicketSummaryCard: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let s = store.summary
        Button {
            store.tab = .tickets
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(s.totalWinner > 0 ? T.gold.opacity(0.16) : T.bg)
                        .frame(width: 42, height: 42)
                    Image(systemName: s.totalWinner > 0 ? "trophy.fill" : "ticket.fill")
                        .font(F(17, .semibold))
                        .foregroundColor(s.totalWinner > 0 ? T.gold : T.sub)
                }

                VStack(alignment: .leading, spacing: 3) {
                    if s.totalWinner > 0 {
                        Text("我的 \(store.tickets.count) 注里，有 \(s.totalWinner) 注中奖了")
                            .font(F(14, .bold))
                            .foregroundColor(T.ink)
                        Text(bestLine(s))
                            .font(F(11.5))
                            .foregroundColor(T.sub)
                    } else {
                        Text("我的 \(store.tickets.count) 注，这期没有中奖")
                            .font(F(14, .semibold))
                            .foregroundColor(T.ink)
                        Text("别灰心，下期继续 · 点这里管理号码")
                            .font(F(11.5))
                            .foregroundColor(T.sub)
                    }
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(F(12, .bold))
                    .foregroundColor(T.faint)
            }
            .padding(14)
            .cardStyle()
        }
        .buttonStyle(PressableStyle())
    }

    private func bestLine(_ s: Store.Summary) -> String {
        let best = s.bestLevel > 0 ? "最好成绩：" + levelName(s.bestLevel) : ""
        return best + " · 固定奖金共 " + String(s.totalMoney) + " 元"
    }

    private func levelName(_ l: Int) -> String {
        switch l {
        case 1: return "一等奖"
        case 2: return "二等奖"
        case 3: return "三等奖"
        case 4: return "四等奖"
        case 5: return "五等奖"
        case 6: return "六等奖"
        default: return ""
        }
    }
}

// MARK: - 奖项明细

struct PrizeCard: View {
    let draw: Draw
    @State private var expanded = false

    private var prizes: [Prize] {
        (draw.prizegrades ?? []).filter { $0.type >= 1 && $0.type <= 6 }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("本期中奖情况")
                    .font(F(14, .bold))
                    .foregroundColor(T.ink)
                Spacer()
                if prizes.count > 3 {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
                    } label: {
                        HStack(spacing: 2) {
                            Text(expanded ? "收起" : "全部奖项")
                            Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        }
                        .font(F(11.5, .semibold))
                        .foregroundColor(T.red)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 15)
            .padding(.bottom, 6)

            ForEach(expanded ? prizes : Array(prizes.prefix(3))) { p in
                prizeRow(p)
            }

            if let content = draw.content, !content.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.circle.fill")
                        .font(F(11))
                        .foregroundColor(T.faint)
                    Text("一等奖分布：\(content)")
                        .font(F(11))
                        .foregroundColor(T.sub)
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 14)
            } else {
                Spacer().frame(height: 10)
            }

            if let link = draw.detailsLink,
               !link.isEmpty,
               let url = URL(string: "https://www.cwl.gov.cn" + link) {
                Link(destination: url) {
                    HStack(spacing: 4) {
                        Image(systemName: "safari.fill")
                            .font(.system(size: 10))
                        Text("查看官方开奖公告")
                            .font(F(11.5, .semibold))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundColor(T.blue)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
            } else {
                Spacer().frame(height: 14)
            }
        }
        .cardStyle()
    }

    private func prizeRow(_ p: Prize) -> some View {
        HStack(spacing: 8) {
            Text(p.levelName)
                .font(F(13, .semibold))
                .foregroundColor(p.type <= 2 ? T.red : T.ink)
                .frame(width: 58, alignment: .leading)
            Text(p.num > 0 ? "\(p.num) 注" : "0 注")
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
        .padding(.vertical, 7)
    }
}

// MARK: - 空状态

struct LoadingCard: View {
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("正在获取最新开奖结果…")
                .font(F(13))
                .foregroundColor(T.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
        .cardStyle()
    }
}

struct EmptyCard: View {
    @EnvironmentObject var store: Store

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark")
                .font(F(34, .light))
                .foregroundColor(T.faint)
            Text("还没拿到开奖数据")
                .font(F(15, .semibold))
                .foregroundColor(T.ink)
            Text("检查一下网络，然后点下面的按钮")
                .font(F(12.5))
                .foregroundColor(T.sub)
            Button {
                Task { await store.refresh() }
            } label: {
                Text("重新获取")
                    .font(F(14, .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(T.red))
            }
            .buttonStyle(PressableStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
        .cardStyle()
    }
}
