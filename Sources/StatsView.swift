import SwiftUI

struct StatsView: View {
    @EnvironmentObject var store: Store
    @State private var recentCount = 30
    @State private var picked: [Int] = []
    @State private var pickedBlue: Int = 0

    private var recent: [Draw] { Array(store.draws.prefix(recentCount)) }

    private func counts(for blue: Bool) -> [Int: Int] {
        var map: [Int: Int] = [:]
        for d in recent {
            if blue {
                map[d.blueNum, default: 0] += 1
            } else {
                for r in d.reds { map[r, default: 0] += 1 }
            }
        }
        return map
    }

    private var maxRed: Int { counts(for: false).values.max() ?? 1 }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader("号码统计", subtitle: "最近 \(recent.count) 期出现次数") {
                Menu {
                    ForEach([30, 50, 100], id: \.self) { n in
                        Button("最近 \(n) 期") { recentCount = n }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("\(recentCount) 期")
                        Image(systemName: "chevron.down")
                    }
                    .font(F(12, .bold))
                    .foregroundColor(T.red)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(T.card))
                    .overlay(Capsule().strokeBorder(T.line, lineWidth: 1))
                }
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    if recent.isEmpty {
                        LoadingCard()
                    } else {
                        TrendCard(recent: recent)
                        redCard
                        blueCard
                        omissionCard
                        randomCard
                        aiCard
                        Text("统计只反映过去的开奖，不代表下期会出。买彩票量力而行。")
                            .font(F(11))
                            .foregroundColor(T.faint)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
            .refreshable {
                await store.refresh(force: true, manual: true)
            }
        }
    }

    private var redCard: some View {
        let map = counts(for: false)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("红球热度")
                    .font(F(14, .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Text("次数越多颜色越深")
                    .font(F(10.5))
                    .foregroundColor(T.faint)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 6), spacing: 7) {
                ForEach(1...33, id: \.self) { n in
                    let c = map[n] ?? 0
                    let ratio = maxRed > 0 ? CGFloat(c) / CGFloat(maxRed) : 0
                    VStack(spacing: 1) {
                        Text(String(format: "%02d", n))
                            .font(F(13, .heavy, design: .rounded))
                            .foregroundColor(T.red)
                        Text("\(c)")
                            .font(F(10, .semibold, design: .rounded))
                            .foregroundColor(T.red.opacity(0.75))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(T.red.opacity(0.06 + 0.20 * ratio))
                    )
                }
            }
        }
        .padding(15)
        .cardStyle()
    }

    private var blueCard: some View {
        let map = counts(for: true)
        let maxBlue = map.values.max() ?? 1
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("蓝球热度")
                    .font(F(14, .bold))
                    .foregroundColor(T.ink)
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 8), spacing: 7) {
                ForEach(1...16, id: \.self) { n in
                    let c = map[n] ?? 0
                    let ratio = maxBlue > 0 ? CGFloat(c) / CGFloat(maxBlue) : 0
                    VStack(spacing: 1) {
                        Text(String(format: "%02d", n))
                            .font(F(12.5, .heavy, design: .rounded))
                            .foregroundColor(T.blue)
                        Text("\(c)")
                            .font(F(9.5, .semibold, design: .rounded))
                            .foregroundColor(T.blue.opacity(0.75))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(T.blue.opacity(0.06 + 0.20 * ratio))
                    )
                }
            }
        }
        .padding(15)
        .cardStyle()
    }

    private var randomCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("随机来一注")
                    .font(F(14, .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Button {
                    drawRandom()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "dice.fill")
                            .font(F(11))
                        Text("换一注")
                            .font(F(12, .bold))
                    }
                    .foregroundColor(T.red)
                }
            }

            if picked.isEmpty {
                Text("手气好的时候点一下，随机出一注 6+1")
                    .font(F(12))
                    .foregroundColor(T.sub)
            } else {
                BallsRow(reds: picked, blue: pickedBlue, spacing: 7, maxSize: 38)
            }

            if !picked.isEmpty {
                Button {
                    store.addTicket(reds: picked, blue: pickedBlue, note: "机选")
                    store.tab = .tickets
                } label: {
                    Text("保存这注")
                        .font(F(13.5, .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(T.red))
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(15)
        .cardStyle()
    }


    // MARK: - 遗漏值

    private var omissionCard: some View {
        let redOmit = omission(recent, blue: false)
        let blueOmit = omission(recent, blue: true)
        let maxRedOmit = redOmit.values.max() ?? 1
        let maxBlueOmit = blueOmit.values.max() ?? 1
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("遗漏值")
                    .font(F(14, .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Text("多少期没出了，越大越「冷」")
                    .font(F(10.5))
                    .foregroundColor(T.faint)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 6) {
                ForEach(1...33, id: \.self) { n in
                    let v = redOmit[n] ?? recent.count
                    VStack(spacing: 1) {
                        Text(String(format: "%02d", n))
                            .font(F(12, .heavy, design: .rounded))
                            .foregroundColor(T.red)
                        Text(v == 0 ? "本期" : "\(v)")
                            .font(F(9.5, .semibold, design: .rounded))
                            .foregroundColor(v == 0 ? T.gold : T.red.opacity(0.7))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(T.red.opacity(0.05 + 0.16 * (maxRedOmit > 0 ? CGFloat(v) / CGFloat(maxRedOmit) : 0)))
                    )
                }
            }

            Text("蓝球遗漏")
                .font(F(12, .semibold))
                .foregroundColor(T.sub)
                .padding(.top, 2)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 6) {
                ForEach(1...16, id: \.self) { n in
                    let v = blueOmit[n] ?? recent.count
                    VStack(spacing: 1) {
                        Text(String(format: "%02d", n))
                            .font(F(11.5, .heavy, design: .rounded))
                            .foregroundColor(T.blue)
                        Text(v == 0 ? "本期" : "\(v)")
                            .font(F(9, .semibold, design: .rounded))
                            .foregroundColor(v == 0 ? T.gold : T.blue.opacity(0.7))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(T.blue.opacity(0.05 + 0.16 * (maxBlueOmit > 0 ? CGFloat(v) / CGFloat(maxBlueOmit) : 0)))
                    )
                }
            }
        }
        .padding(15)
        .cardStyle()
    }

    // MARK: - AI 选号

    private var aiCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(F(12, .semibold))
                    .foregroundColor(T.red)
                Text("AI 参考选号")
                    .font(F(14, .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Text("DeepSeek")
                    .font(F(10, .semibold))
                    .foregroundColor(T.faint)
            }

            if !store.aiKeySet {
                Text("还没填 DeepSeek API Key。到右上角齿轮 →「DeepSeek AI 选号」里填自己的 Key，就能让 AI 按最近 50 期数据给一注参考。")
                    .font(F(11.5))
                    .foregroundColor(T.sub)
                    .lineSpacing(3)
            } else if let pick = store.aiPick {
                BallsRow(reds: pick.reds, blue: pick.blue, spacing: 6, maxSize: 36)
                    .padding(.top, 2)
                Text(pick.reason)
                    .font(F(11.5))
                    .foregroundColor(T.sub)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button {
                        Task { await store.runAIPick() }
                    } label: {
                        Text(store.aiLoading ? "思考中…" : "再来一注")
                            .font(F(13, .semibold))
                            .foregroundColor(T.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(T.softRed))
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(store.aiLoading)

                    Button {
                        store.addTicket(reds: pick.reds, blue: pick.blue, note: "AI 参考")
                    } label: {
                        Text("保存这注")
                            .font(F(13, .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(T.red))
                    }
                    .buttonStyle(PressableStyle())
                }
            } else {
                Text("按最近 50 期的热度、遗漏、奇偶/大小比例，让 DeepSeek 给下一期一注参考号码。保存后显示「待开奖」，开奖后自动对奖。慢的话要等 10 秒。")
                    .font(F(11.5))
                    .foregroundColor(T.sub)
                    .lineSpacing(3)

                Button {
                    Task { await store.runAIPick() }
                } label: {
                    HStack(spacing: 6) {
                        if store.aiLoading {
                            ProgressView().scaleEffect(0.7).tint(.white)
                        }
                        Text(store.aiLoading ? "AI 正在选号…" : "让 AI 选一注")
                            .font(F(13.5, .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(store.aiLoading ? T.faint : T.red)
                    )
                }
                .buttonStyle(PressableStyle())
                .disabled(store.aiLoading)
            }

            if let e = store.aiError {
                Text(e)
                    .font(F(11))
                    .foregroundColor(T.red)
            }

            Text("彩票是独立随机事件，AI 号码只是参考，不能预测结果。")
                .font(F(10))
                .foregroundColor(T.faint)
        }
        .padding(15)
        .cardStyle()
    }

    private func drawRandom() {
        var pool = Array(1...33)
        pool.shuffle()
        picked = Array(pool.prefix(6)).sorted()
        pickedBlue = Int.random(in: 1...16)
    }
}


// MARK: - 走势图

struct TrendCard: View {
    let recent: [Draw]

    private var sums: [Int] { recent.reversed().map { $0.reds.reduce(0, +) } }
    private var spans: [Int] { recent.reversed().map { ($0.reds.max() ?? 0) - ($0.reds.min() ?? 0) } }
    private var odds: [Int] { recent.reversed().map { $0.reds.filter { $0 % 2 == 1 }.count } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("走势")
                    .font(F(14, .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Text("近 \(recent.count) 期，从旧到新")
                    .font(F(10.5))
                    .foregroundColor(T.faint)
            }

            trendRow(title: "和值", values: sums, range: 21...183, color: T.red, suffix: "")
            trendRow(title: "跨度", values: spans, range: 0...33, color: T.blue, suffix: "")
            trendRow(title: "奇数个数", values: odds, range: 0...6, color: T.gold, suffix: " 个")
        }
        .padding(15)
        .cardStyle()
    }

    private func trendRow(title: String, values: [Int], range: ClosedRange<Int>, color: Color, suffix: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(title)
                    .font(F(12, .semibold))
                    .foregroundColor(T.sub)
                Spacer()
                if let last = values.last {
                    Text("\(last)\(suffix)")
                        .font(F(13, .bold, design: .rounded))
                        .foregroundColor(color)
                }
            }
            Sparkline(values: values, range: range, color: color)
        }
    }
}

struct Sparkline: View {
    let values: [Int]
    let range: ClosedRange<Int>
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let step = values.count > 1 ? w / CGFloat(values.count - 1) : w
            let span = max(1, range.upperBound - range.lowerBound)

            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h))
                    p.addLine(to: CGPoint(x: 0, y: 0))
                }
                .stroke(T.line.opacity(0.6), lineWidth: 1)
                .frame(height: h)

                Path { p in
                    for (i, v) in values.enumerated() {
                        let x = CGFloat(i) * step
                        let t = CGFloat(v - range.lowerBound) / CGFloat(span)
                        let y = h - max(0, min(1, t)) * h
                        if i == 0 { p.move(to: CGPoint(x: x, y: y)) }
                        else { p.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))

                if let last = values.last {
                    let x = CGFloat(values.count - 1) * step
                    let t = CGFloat(last - range.lowerBound) / CGFloat(span)
                    let y = h - max(0, min(1, t)) * h
                    Circle()
                        .fill(color)
                        .frame(width: 6, height: 6)
                        .position(x: min(max(3, x), w - 3), y: y)
                }
            }
        }
        .frame(height: 44)
    }
}
