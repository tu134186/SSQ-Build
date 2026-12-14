import SwiftUI
import UIKit

struct TicketsView: View {
    @EnvironmentObject var store: Store
    @State private var showPicker = false
    @State private var selecting = false
    @State private var selected: Set<UUID> = []
    @State private var confirmDelete = false

    private var ledgerCard: some View { LedgerCard() }

    private func selectionCircle(_ on: Bool) -> some View {
        ZStack {
            Circle()
                .fill(on ? T.red : T.card)
                .frame(width: 22, height: 22)
            Circle()
                .strokeBorder(on ? T.red : T.line, lineWidth: 1.5)
                .frame(width: 22, height: 22)
            if on {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
            }
        }
    }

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
                HStack(spacing: 10) {
                    if !store.tickets.isEmpty {
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                selecting.toggle()
                                selected.removeAll()
                            }
                        } label: {
                            Text(selecting ? "完成" : "多选")
                                .font(F(12.5, .semibold))
                                .foregroundColor(T.sub)
                        }
                    }
                    Button {
                        showPicker = true
                    } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(F(12, .bold))
                        Text("添加")
                            .font(F(12.5, .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(T.red))
                }
                    .buttonStyle(PressableStyle())
                }
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    if store.tickets.isEmpty {
                        EmptyTicketsCard {
                            showPicker = true
                        }
                    } else {
                        ledgerCard
                        if let d = store.latest {
                            Text("对照第 \(d.code) 期（\(d.shortDate)）开奖结果")
                                .font(F(11.5, .medium))
                                .foregroundColor(T.faint)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 4)
                                .padding(.bottom, 2)
                        }
                        ForEach(store.tickets) { t in
                            if selecting {
                                Button {
                                    if selected.contains(t.id) {
                                        selected.remove(t.id)
                                    } else {
                                        selected.insert(t.id)
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        selectionCircle(selected.contains(t.id))
                                        TicketRow(ticket: t, showActions: false)
                                    }
                                }
                                .buttonStyle(PressableStyle())
                            } else {
                                TicketRow(ticket: t)
                            }
                        }

                        Button {
                            store.tab = .stats
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "chart.bar.fill")
                                    .font(F(11))
                                Text("看看最近哪些号码出得多")
                                    .font(F(12.5, .semibold))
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
                        .font(F(11))
                        .foregroundColor(T.faint)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
            .refreshable {
                await store.refresh(force: true, manual: true)
            }

            if selecting {
                HStack(spacing: 10) {
                    Button {
                        if selected.count == store.tickets.count {
                            selected.removeAll()
                        } else {
                            selected = Set(store.tickets.map { $0.id })
                        }
                    } label: {
                        Text(selected.count == store.tickets.count ? "取消全选" : "全选")
                            .font(F(13.5, .semibold))
                            .foregroundColor(T.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(T.softRed))
                    }
                    .buttonStyle(PressableStyle())

                    Button {
                        confirmDelete = true
                    } label: {
                        Text(selected.isEmpty ? "删除" : "删除 \(selected.count) 注")
                            .font(F(13.5, .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(selected.isEmpty ? T.faint : T.red)
                            )
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(selected.isEmpty)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 10)
                .background(T.card)
                .overlay(Rectangle().fill(T.line).frame(height: 1), alignment: .top)
            }
        }
        .alert("删除 \(selected.count) 注？", isPresented: $confirmDelete) {
            Button("删除", role: .destructive) {
                store.deleteTickets(ids: selected)
                selected.removeAll()
                selecting = false
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后这些号码记录就没了，不能恢复。")
        }
        .sheet(isPresented: $showPicker) {
            NumberPickerView().environmentObject(store)
        }
    }
}

struct LedgerCard: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let l = store.ledger
        HStack(spacing: 0) {
            statBlock("累计投入", "\(l.cost) 元", T.ink)
            Rectangle().fill(T.line).frame(width: 1, height: 26)
            statBlock("累计中奖", "\(l.won) 元", l.won > 0 ? T.gold : T.ink)
            Rectangle().fill(T.line).frame(width: 1, height: 26)
            statBlock("本期", "\(l.thisPeriod) 元", l.thisPeriod > 0 ? T.red : T.ink)
        }
        .padding(.vertical, 12)
        .cardStyle(radius: 15)
    }

    private func statBlock(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(F(10.5))
                .foregroundColor(T.faint)
            Text(value)
                .font(F(14, .bold, design: .rounded))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
    }
}

struct TicketRow: View {
    let ticket: Ticket
    var showActions: Bool = true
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
                HStack(spacing: 6) {
                    Text("已守 \(store.heldPeriods(ticket)) 期")
                        .font(F(10))
                        .foregroundColor(T.faint)
                    if let pending = ticket.history.values
                        .filter({ !$0.claimed && !$0.expired })
                        .max(by: { $0.date < $1.date }) {
                        Text("待兑 \(pending.money) 元 · 剩 \(pending.daysLeft) 天")
                            .font(F(10, .semibold))
                            .foregroundColor(T.gold)
                    }
                    if ticket.multiple > 1 {
                        Text("x\(ticket.multiple)")
                            .font(F(10, .bold, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(T.red.opacity(0.85)))
                    }
                    if !ticket.note.isEmpty {
                        Text(ticket.note)
                            .font(F(11))
                            .foregroundColor(T.sub)
                            .lineLimit(1)
                    }
                    if ticket.totalWon > 0 {
                        Text("累计中 \(ticket.totalWon) 元")
                            .font(F(10.5, .semibold))
                            .foregroundColor(T.gold)
                    }
                }
            }

            Spacer(minLength: 4)

            if store.isPending(ticket) {
                VStack(alignment: .trailing, spacing: 3) {
                    Text("待开奖")
                        .font(F(12.5, .bold))
                        .foregroundColor(T.blue)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(T.softBlue))
                    Text("下一期开奖后自动对奖")
                        .font(F(10.5))
                        .foregroundColor(T.faint)
                        .lineLimit(1)
                }
            } else if let h = hit {
                VStack(alignment: .trailing, spacing: 3) {
                    Text(h.isWinner ? h.levelName : "没中")
                        .font(F(12.5, .bold))
                        .foregroundColor(h.isWinner ? .white : T.faint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(h.isWinner ? T.gold : T.bg)
                        )
                    Text(h.isWinner && h.fixedMoney > 0 ? "\(h.fixedMoney) 元" : h.summary)
                        .font(F(10.5))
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
                    .font(F(14, .bold))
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
                    .font(F(26, .light))
                    .foregroundColor(T.red)
            }

            Text("还没记录号码")
                .font(F(15.5, .bold))
                .foregroundColor(T.ink)

            Text("在彩票店买完两块钱一注，随手把号码存进来。\n以后开奖，打开就能看到中没中。")
                .font(F(12.5))
                .foregroundColor(T.sub)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            Button(action: action) {
                Text("记一注号码")
                    .font(F(14, .bold))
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
    @State private var blues: Set<Int> = []
    @State private var note: String = ""
    @State private var multiple: Int = 1
    @State private var complex: Bool = false

    private var betCount: Int { Lottery.betCount(reds: reds.count, blues: blues.count) }
    private var totalCost: Int { betCount * 2 * multiple }

    private var canSave: Bool {
        if complex {
            return reds.count >= 6 && reds.count <= 10 && blues.count >= 1 && blues.count <= 3 && betCount > 1
        }
        return reds.count == 6 && blues.count == 1
    }

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    modeRow
                    previewBox

                    pickerSection(title: "红球", hint: complex ? "已选 \(reds.count)/10" : "已选 \(reds.count)/6") {
                        grid(range: 1...33, isBlue: false)
                    }
                    pickerSection(title: "蓝球", hint: complex ? "已选 \(blues.count)/3" : (blues.isEmpty ? "还没选" : "已选 1 个")) {
                        grid(range: 1...16, isBlue: true)
                    }

                    multipleRow
                    summaryRow

                    Button {
                        randomPick()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "dice.fill")
                                .font(F(13))
                            Text(complex ? "随机复式" : "机选一注")
                                .font(F(14, .bold))
                        }
                        .foregroundColor(T.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(T.softRed))
                    }
                    .buttonStyle(PressableStyle())

                    TextField("备注（选填，比如「彩票店买的」）", text: $note)
                        .font(F(13.5))
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(T.card))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.line, lineWidth: 1))

                    Button {
                        save()
                    } label: {
                        Text(canSave ? "保存 \(betCount) 注 · 共 \(totalCost) 元" : (complex ? "请选 6-10 个红球 + 1-3 个蓝球" : "请选满 6 红 1 蓝"))
                            .font(F(15, .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(canSave ? T.red : T.faint)
                            )
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(!canSave)
                    .padding(.bottom, 10)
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
            }
        }
    }

    private var modeRow: some View {
        HStack(spacing: 8) {
            modeChip("单式", false)
            modeChip("复式", true)
            Spacer()
            if complex {
                Text("红球 7-10 个，蓝球 1-3 个")
                    .font(F(10.5))
                    .foregroundColor(T.faint)
            }
        }
    }

    private func modeChip(_ title: String, _ value: Bool) -> some View {
        let selected = complex == value
        return Button {
            complex = value
            if !complex {
                if reds.count > 6 {
                    reds = Set(Array(reds).prefix(6))
                }
                if blues.count > 1 {
                    blues = Set(Array(blues).prefix(1))
                }
            }
        } label: {
            Text(title)
                .font(F(13, .semibold))
                .foregroundColor(selected ? .white : T.sub)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(selected ? T.red : T.card)
                )
                .overlay(Capsule().strokeBorder(selected ? Color.clear : T.line, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }

    private var previewBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            if reds.isEmpty && blues.isEmpty {
                Text("红球选 6 个，蓝球选 1 个" + (complex ? "（复式可多选）" : ""))
                    .font(F(12.5))
                    .foregroundColor(T.sub)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                    ForEach(reds.sorted(), id: \.self) { n in
                        Ball(n: n, isBlue: false, size: 32)
                    }
                    ForEach(blues.sorted(), id: \.self) { n in
                        Ball(n: n, isBlue: true, size: 32)
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(T.bg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var multipleRow: some View {
        HStack(spacing: 8) {
            Text("倍数")
                .font(F(13, .semibold))
                .foregroundColor(T.ink)
            ForEach([1, 2, 3, 5], id: \.self) { m in
                Button {
                    multiple = m
                } label: {
                    Text("x\(m)")
                        .font(F(12.5, .bold, design: .rounded))
                        .foregroundColor(multiple == m ? .white : T.sub)
                        .frame(width: 44, height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(multiple == m ? T.red : T.card)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(multiple == m ? Color.clear : T.line, lineWidth: 1)
                        )
                }
                .buttonStyle(PressableStyle())
            }
            Spacer()
        }
    }

    private var summaryRow: some View {
        HStack {
            Text(complex ? "复式注数" : "本注花费")
                .font(F(12))
                .foregroundColor(T.sub)
            Spacer()
            Text(complex ? "\(betCount) 注 · 共 \(totalCost) 元" : "\(totalCost) 元")
                .font(F(13, .bold, design: .rounded))
                .foregroundColor(T.ink)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(T.bg)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func pickerSection<Content: View>(title: String, hint: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(F(13.5, .bold))
                    .foregroundColor(T.ink)
                Spacer()
                Text(hint)
                    .font(F(11, .medium))
                    .foregroundColor(T.faint)
            }
            content()
        }
    }

    private func grid(range: ClosedRange<Int>, isBlue: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
            ForEach(Array(range), id: \.self) { n in
                let selected = isBlue ? blues.contains(n) : reds.contains(n)
                Button {
                    if isBlue { toggleBlue(n) } else { toggleRed(n) }
                } label: {
                    Text(String(format: "%02d", n))
                        .font(F(13, .bold, design: .rounded))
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

    private func toggleRed(_ n: Int) {
        if reds.contains(n) {
            reds.remove(n)
        } else if reds.count < (complex ? 10 : 6) {
            reds.insert(n)
        } else {
            store.toast = complex ? "复式最多选 10 个红球" : "红球最多选 6 个"
        }
    }

    private func toggleBlue(_ n: Int) {
        if complex {
            if blues.contains(n) {
                blues.remove(n)
            } else if blues.count < 3 {
                blues.insert(n)
            } else {
                store.toast = "复式最多选 3 个蓝球"
            }
        } else {
            blues = [n]
        }
    }

    private func randomPick() {
        var pool = Array(1...33)
        pool.shuffle()
        reds = Set(pool.prefix(complex ? 8 : 6))
        var bpool = Array(1...16)
        bpool.shuffle()
        blues = Set(bpool.prefix(complex ? 2 : 1))
    }

    private func save() {
        if complex {
            let added = store.addComplex(
                reds: Array(reds),
                blues: Array(blues),
                multiple: multiple,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            if added > 0 { presentationMode.wrappedValue.dismiss() }
        } else {
            guard let b = blues.first else { return }
            let ok = store.addTicket(
                reds: Array(reds),
                blue: b,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                multiple: multiple
            )
            if ok { presentationMode.wrappedValue.dismiss() }
        }
    }
}
