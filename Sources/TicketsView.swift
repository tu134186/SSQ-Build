import SwiftUI

struct TicketsView: View {
    @EnvironmentObject var store: Store
    @State private var showPicker = false

    private var subtitle: String {
        if store.tickets.isEmpty { return "把买过的号码存进来，开奖自动算" }
        let s = store.summary
        if s.totalWinner > 0 {
            return "\(store.tickets.count) 注 · 这期中奖 \(s.totalWinner) 注"
        }
        return "\(store.tickets.count) 注 · 对最新一期开奖"
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader("我的号码", subtitle: subtitle) {
                Button {
                    showPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                        Text("添加")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(T.red))
                }
                .buttonStyle(PressableStyle())
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    if store.tickets.isEmpty {
                        EmptyTicketsCard {
                            showPicker = true
                        }
                    } else {
                        if let d = store.latest {
                            Text("对照第 \(d.code) 期（\(d.shortDate)）开奖结果")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(T.faint)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 4)
                                .padding(.bottom, 2)
                        }
                        ForEach(store.tickets) { t in
                            TicketRow(ticket: t)
                        }

                        Button {
                            store.tab = .stats
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "chart.bar.fill")
                                    .font(.system(size: 11))
                                Text("看看最近哪些号码出得多")
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundColor(T.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(T.card))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.line, lineWidth: 1))
                        }
                        .buttonStyle(PressableStyle())
                        .padding(.top, 4)
                    }

                    Text("彩票中奖是随机的，这里只帮你算，不预测结果。")
                        .font(.system(size: 11))
                        .foregroundColor(T.faint)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
        }
        .sheet(isPresented: $showPicker) {
            NumberPickerView()
        }
    }
}

struct TicketRow: View {
    let ticket: Ticket
    @EnvironmentObject var store: Store

    private var hit: HitInfo? { store.hit(for: ticket) }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    ForEach(Array(ticket.reds.enumerated()), id: \.offset) { item in
                        Ball(n: item.element, isBlue: false, size: 26)
                    }
                    Ball(n: ticket.blue, isBlue: true, size: 26)
                }
                if !ticket.note.isEmpty {
                    Text(ticket.note)
                        .font(.system(size: 11))
                        .foregroundColor(T.sub)
                }
            }

            Spacer(minLength: 4)

            if let h = hit {
                VStack(alignment: .trailing, spacing: 3) {
                    Text(h.isWinner ? h.levelName : "没中")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(h.isWinner ? .white : T.faint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(h.isWinner ? T.gold : T.bg)
                        )
                    Text(h.isWinner && h.fixedMoney > 0 ? "\(h.fixedMoney) 元" : h.summary)
                        .font(.system(size: 10.5))
                        .foregroundColor(h.isWinner ? T.gold : T.faint)
                        .lineLimit(1)
                }
            }

            Menu {
                Button(role: .destructive) {
                    store.deleteTicket(ticket)
                } label: {
                    Label("删除这注", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(T.faint)
                    .frame(width: 26, height: 30)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .cardStyle(radius: 15)
    }
}

struct EmptyTicketsCard: View {
    let action: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(T.softRed)
                    .frame(width: 62, height: 62)
                Image(systemName: "ticket")
                    .font(.system(size: 26, weight: .light))
                    .foregroundColor(T.red)
            }

            Text("还没记录号码")
                .font(.system(size: 15.5, weight: .bold))
                .foregroundColor(T.ink)

            Text("在彩票店买完两块钱一注，随手把号码存进来。\n以后开奖，打开就能看到中没中。")
                .font(.system(size: 12.5))
                .foregroundColor(T.sub)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            Button(action: action) {
                Text("记一注号码")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(T.red))
            }
            .buttonStyle(PressableStyle())
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 20)
        .cardStyle()
    }
}

// MARK: - 选号

struct NumberPickerView: View {
    @EnvironmentObject var store: Store
    @Environment(\.presentationMode) private var presentationMode

    @State private var reds: Set<Int> = []
    @State private var blue: Int? = nil
    @State private var note: String = ""

    private var canSave: Bool { reds.count == 6 && blue != nil }

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    // 预览
                    VStack(spacing: 8) {
                        if reds.isEmpty && blue == nil {
                            Text("点下面的号码选号，红球选 6 个，蓝球选 1 个")
                                .font(.system(size: 12.5))
                                .foregroundColor(T.sub)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        } else {
                            HStack(spacing: 6) {
                                ForEach(reds.sorted(), id: \.self) { n in
                                    Ball(n: n, isBlue: false, size: 34)
                                }
                                if let b = blue {
                                    Ball(n: b, isBlue: true, size: 34)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(T.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    pickerSection(title: "红球", hint: "已选 \(reds.count)/6") {
                        grid(range: 1...33, isBlue: false)
                    }

                    pickerSection(title: "蓝球", hint: blue == nil ? "还没选" : "已选 1 个") {
                        grid(range: 1...16, isBlue: true)
                    }

                    Button {
                        randomPick()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "dice.fill")
                                .font(.system(size: 13))
                            Text("机选一注")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundColor(T.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(T.softRed))
                    }
                    .buttonStyle(PressableStyle())

                    TextField("备注（选填，比如「彩票店买的」）", text: $note)
                        .font(.system(size: 13.5))
                        .padding(13)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.white))
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(T.line, lineWidth: 1))
                }
                .padding(16)
            }
            .background(T.bg.ignoresSafeArea())
            .navigationTitle("记一注号码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { presentationMode.wrappedValue.dismiss() }
                        .foregroundColor(T.sub)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(canSave ? T.red : T.faint)
                        .disabled(!canSave)
                }
            }
        }
    }

    private func pickerSection<Content: View>(title: String, hint: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(title)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Text(hint)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(T.faint)
            }
            content()
        }
    }

    private func grid(range: ClosedRange<Int>, isBlue: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 7) {
            ForEach(Array(range), id: \.self) { n in
                let selected = isBlue ? (blue == n) : reds.contains(n)
                Button {
                    toggle(n, isBlue: isBlue)
                } label: {
                    Text(String(format: "%02d", n))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(selected ? .white : (isBlue ? T.blue : T.red))
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(selected ? (isBlue ? T.blue : T.red) : T.card)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(selected ? Color.clear : T.line, lineWidth: 1)
                        )
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    private func toggle(_ n: Int, isBlue: Bool) {
        if isBlue {
            blue = (blue == n) ? nil : n
        } else {
            if reds.contains(n) {
                reds.remove(n)
            } else if reds.count < 6 {
                reds.insert(n)
            } else {
                store.toast = "红球最多选 6 个"
            }
        }
    }

    private func randomPick() {
        var pool = Array(1...33)
        pool.shuffle()
        reds = Set(pool.prefix(6))
        blue = Int.random(in: 1...16)
    }

    private func save() {
        guard let b = blue, reds.count == 6 else { return }
        store.addTicket(reds: Array(reds), blue: b, note: note.trimmingCharacters(in: .whitespacesAndNewlines))
        presentationMode.wrappedValue.dismiss()
    }
}
