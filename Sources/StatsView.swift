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
                    .font(.system(size: 12, weight: .bold))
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
                        redCard
                        blueCard
                        randomCard
                        Text("统计只反映过去的开奖，不代表下期会出。买彩票量力而行。")
                            .font(.system(size: 11))
                            .foregroundColor(T.faint)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
        }
    }

    private var redCard: some View {
        let map = counts(for: false)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("红球热度")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Text("次数越多颜色越深")
                    .font(.system(size: 10.5))
                    .foregroundColor(T.faint)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 6), spacing: 7) {
                ForEach(1...33, id: \.self) { n in
                    let c = map[n] ?? 0
                    let ratio = maxRed > 0 ? CGFloat(c) / CGFloat(maxRed) : 0
                    VStack(spacing: 1) {
                        Text(String(format: "%02d", n))
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundColor(T.red)
                        Text("\(c)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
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
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(T.ink)
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 8), spacing: 7) {
                ForEach(1...16, id: \.self) { n in
                    let c = map[n] ?? 0
                    let ratio = maxBlue > 0 ? CGFloat(c) / CGFloat(maxBlue) : 0
                    VStack(spacing: 1) {
                        Text(String(format: "%02d", n))
                            .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                            .foregroundColor(T.blue)
                        Text("\(c)")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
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
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Button {
                    drawRandom()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "dice.fill")
                            .font(.system(size: 11))
                        Text("换一注")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(T.red)
                }
            }

            if picked.isEmpty {
                Text("手气好的时候点一下，随机出一注 6+1")
                    .font(.system(size: 12))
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
                        .font(.system(size: 13.5, weight: .bold))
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

    private func drawRandom() {
        var pool = Array(1...33)
        pool.shuffle()
        picked = Array(pool.prefix(6)).sorted()
        pickedBlue = Int.random(in: 1...16)
    }
}
