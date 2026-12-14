import Foundation
import Combine

enum HomeTab: Int {
    case latest = 0
    case history = 1
    case tickets = 2
    case stats = 3
}

final class Store: ObservableObject {
    @Published var draws: [Draw] = []
    @Published var tickets: [Ticket] = []
    @Published var loading = false
    @Published var errorText: String?
    @Published var lastUpdated: Date?
    @Published var tab: HomeTab = .latest
    @Published var toast: String?
    @Published var aiPick: AIPick?
    @Published var aiLoading = false
    @Published var aiError: String?
    @Published var aiKeySet: Bool = AppPref.hasAIKey
    @Published var hasMoreHistory = true
    @Published var loadingMore = false
    private var loadedPage = 1

    private let cacheKey = "ssq_draws_v1"
    private let cacheTimeKey = "ssq_draws_time_v1"
    private let ticketsKey = "ssq_tickets_v1"

    init() {
        loadCache()
        loadTickets()
    }

    // MARK: - 开奖数据

    var latest: Draw? { draws.first }

    var nextDrawDate: Date { DrawSchedule.nextDraw() }

    var shouldHaveNewDraw: Bool {
        guard let latest = latest else { return false }
        let lastTime = DrawSchedule.lastDrawTime()
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "yyyy-MM-dd"
        let lastDay = f.string(from: lastTime)
        return latest.dateText < lastDay
    }

    private var lastRefreshAt: Date = .distantPast
    private var retryTask: Task<Void, Never>?
    private var retryCount = 0

    @MainActor
    func refresh(silent: Bool = false, force: Bool = false, manual: Bool = false) async {
        if loading { return }
        // 3 秒内重复触发就直接忽略（回前台、定时器、onAppear 会撞在一起）
        if !force && Date().timeIntervalSince(lastRefreshAt) < 3 { return }
        lastRefreshAt = Date()
        loading = true
        do {
            let list: [Draw]
            do {
                list = try await Api.fetch(limit: 100, page: 1)
            } catch {
                // 等 2 秒再试一次（可能是偶发抖动）
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                list = try await Api.fetch(limit: 100, page: 1)
            }
            let oldLatest = draws.first?.code
            var map: [String: Draw] = [:]
            for d in list { map[d.code] = d }
            for d in draws where map[d.code] == nil { map[d.code] = d }
            draws = map.values.sorted { $0.code > $1.code }
            if loadedPage == 1 { hasMoreHistory = list.count >= 100 }
            lastUpdated = Date()
            errorText = nil
            retryTask?.cancel()
            retryCount = 0
            saveCache()
            if manual {
                toast = "已是最新"
            }

            if let d = draws.first {
                recordHits(draw: d)
                if oldLatest != nil && oldLatest != d.code {
                    notifyWinners(draw: d)
                }
            }
        } catch {
            loading = false
            // 请求被取消（切页面、切后台）不算失败，不提示
            if case ApiError.cancelled = error {
                return
            }
            if !silent || draws.isEmpty {
                errorText = (error as? ApiError)?.errorDescription ?? "刷新失败，稍后再试"
            }
            scheduleRetry()
            return
        }
        loading = false
    }

    /// 再往前加载 100 期
    @MainActor
    func loadMore() async {
        if loadingMore || !hasMoreHistory { return }
        loadingMore = true
        do {
            let next = loadedPage + 1
            let list = try await Api.fetch(limit: next * 100, page: next)
            if list.isEmpty {
                hasMoreHistory = false
            } else {
                var map: [String: Draw] = [:]
                for d in draws { map[d.code] = d }
                for d in list where map[d.code] == nil { map[d.code] = d }
                draws = map.values.sorted { $0.code > $1.code }
                loadedPage = next
                if list.count < 100 { hasMoreHistory = false }
                saveCache()
            }
        } catch {
            toast = "加载失败，稍后再试"
        }
        loadingMore = false
    }

    /// 把每注在最新一期的中奖金额写进历史（只在有奖时记）
    private func recordHits(draw: Draw) {
        var changed = false
        for i in tickets.indices {
            // 开奖之后才记的票没参加这期，不能记中奖
            if isPending(tickets[i]) { continue }
            if tickets[i].history[draw.code] != nil { continue }
            let h = Judge.hit(ticket: tickets[i], draw: draw)
            if h.isWinner {
                tickets[i].history[draw.code] = WinRecord(
                    code: draw.code,
                    money: h.fixedMoney * max(1, tickets[i].multiple),
                    date: Date()
                )
                changed = true
            }
        }
        if changed { saveTickets() }
    }

    private func notifyWinners(draw: Draw) {
        guard AppPref.notifyWin, !tickets.isEmpty else { return }
        let winners: [(Ticket, HitInfo)] = tickets.compactMap { t in
            if isPending(t) { return nil }
            let h = Judge.hit(ticket: t, draw: draw)
            return h.isWinner ? (t, h) : nil
        }
        guard !winners.isEmpty else { return }
        Notifier.shared.postWin(draw: draw, winners: winners)
        Notifier.shared.scheduleClaimReminder()
    }

    // MARK: - 我的号码

    @discardableResult
    func addTicket(reds: [Int], blue: Int, note: String = "", multiple: Int = 1, silent: Bool = false) -> Bool {
        let m = max(1, min(99, multiple))
        let t = Ticket(reds: reds.sorted(), blue: blue, note: note, multiple: m)
        if tickets.contains(where: { $0.reds.sorted() == t.reds && $0.blue == t.blue }) {
            if !silent { toast = "这注号码已经有了" }
            return false
        }
        tickets.insert(t, at: 0)
        saveTickets()
        if !silent { toast = "已保存 1 注" }
        if let d = latest { recordHits(draw: d) }
        return true
    }

    /// 复式：拆成多注保存，返回保存注数
    @discardableResult
    func addComplex(reds: [Int], blues: [Int], multiple: Int, note: String = "") -> Int {
        let combos = Lottery.combinations(reds.sorted(), 6)
        var added = 0
        for combo in combos {
            for b in blues.sorted() {
                if addTicket(reds: combo, blue: b, note: note.isEmpty ? "复式" : note, multiple: multiple, silent: true) {
                    added += 1
                }
            }
        }
        toast = added > 0 ? "已保存 \(added) 注" : "这些号码都已经记过了"
        return added
    }

    func deleteTicket(_ t: Ticket) {
        tickets.removeAll { $0.id == t.id }
        saveTickets()
    }

    @discardableResult
    func deleteTickets(ids: Set<UUID>) -> Int {
        let n = tickets.filter { ids.contains($0.id) }.count
        guard n > 0 else { return 0 }
        tickets.removeAll { ids.contains($0.id) }
        saveTickets()
        toast = "已删除 \(n) 注"
        return n
    }

    func deleteTickets(at offsets: IndexSet) {
        tickets.remove(atOffsets: offsets)
        saveTickets()
    }

    /// 这一注是否在最新一期开奖之后才记的（还没参加开奖）
    func isPending(_ t: Ticket) -> Bool {
        guard let d = latest else { return false }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let day = f.date(from: d.dateText) else { return false }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let drawTime = cal.date(bySettingHour: 21, minute: 15, second: 0, of: day) else { return false }
        return t.createdAt > drawTime
    }

    func hit(for t: Ticket) -> HitInfo? {
        guard let d = latest else { return nil }
        if isPending(t) { return nil }
        return Judge.hit(ticket: t, draw: d)
    }

    /// 等待开奖的注数
    var pendingCount: Int {
        tickets.filter { isPending($0) }.count   // 注意：isPending 用 self.latest
    }

    // MARK: - 账本

    struct Ledger {
        var cost: Int = 0
        var won: Int = 0
        var thisPeriod: Int = 0
        var tickets: Int = 0
    }

    var ledger: Ledger {
        var l = Ledger()
        l.tickets = tickets.count
        var won = 0
        for t in tickets {
            l.cost += t.cost
            won += t.history.values.reduce(0) { $0 + $1.money }
        }
        l.won = won
        if let d = latest {
            for t in tickets {
                if let v = t.history[d.code] { l.thisPeriod += v.money }
            }
        }
        return l
    }

    struct Summary {
        var totalWinner = 0
        var totalMoney = 0
        var bestLevel = 0
    }

    var summary: Summary {
        var s = Summary()
        for t in tickets {
            guard let h = hit(for: t) else { continue }
            if h.isWinner {
                s.totalWinner += 1
                s.totalMoney += h.fixedMoney * max(1, t.multiple)
                if s.bestLevel == 0 || h.level < s.bestLevel { s.bestLevel = h.level }
            }
        }
        return s
    }


    // MARK: - 兑奖 / 守号 / 账单

    /// 还没兑的奖（按中奖时间倒序）
    var pendingClaims: [(Ticket, WinRecord)] {
        var out: [(Ticket, WinRecord)] = []
        for t in tickets {
            for r in t.history.values where !r.claimed && !r.expired {
                out.append((t, r))
            }
        }
        return out.sorted { $0.1.date > $1.1.date }
    }

    /// 所有中奖记录（含已兑、已过期）
    var winTimeline: [(Ticket, WinRecord)] {
        var out: [(Ticket, WinRecord)] = []
        for t in tickets {
            for r in t.history.values { out.append((t, r)) }
        }
        return out.sorted { $0.1.date > $1.1.date }
    }

    func markClaimed(ticketID: UUID, code: String) {
        guard let i = tickets.firstIndex(where: { $0.id == ticketID }),
              var rec = tickets[i].history[code] else { return }
        rec.claimed = true
        tickets[i].history[code] = rec
        saveTickets()
        toast = "已标记为兑奖"
    }

    private var heldCache: [UUID: Int] = [:]
    private var heldCacheKey = ""

    /// 这注买入后已经开过几期（守了几期）
    func heldPeriods(_ t: Ticket) -> Int {
        let key = draws.first?.code ?? ""
        if heldCacheKey != key {
            heldCache.removeAll()
            heldCacheKey = key
        }
        if let v = heldCache[t.id] { return v }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        let start = f.string(from: t.createdAt)
        let n = draws.filter { $0.dateText >= start }.count
        heldCache[t.id] = n
        return n
    }

    struct Yearly {
        var year: Int = 0
        var cost: Int = 0
        var won: Int = 0
        var tickets: Int = 0
        var wins: Int = 0
        var profit: Int { won - cost }
    }

    var yearly: Yearly {
        let cal = Calendar.current
        let y = cal.component(.year, from: Date())
        var r = Yearly(year: y)
        for t in tickets {
            if cal.component(.year, from: t.createdAt) == y {
                r.cost += t.cost
                r.tickets += 1
            }
            for rec in t.history.values where cal.component(.year, from: rec.date) == y {
                r.won += rec.money
                r.wins += 1
            }
        }
        return r
    }

    // MARK: - 导入导出

    var exportText: String { TicketCodec.encode(tickets) }

    @discardableResult
    func importText(_ text: String) -> Int {
        let parsed = TicketCodec.decode(text)
        var added = 0
        for t in parsed {
            if tickets.contains(where: { $0.reds.sorted() == t.reds.sorted() && $0.blue == t.blue }) {
                continue
            }
            tickets.append(t)
            added += 1
        }
        if added > 0 {
            tickets.sort { $0.createdAt > $1.createdAt }
            saveTickets()
            if let d = latest { recordHits(draw: d) }
        }
        toast = added > 0 ? "导入了 \(added) 注" : "没有可导入的新号码"
        return added
    }

    // MARK: - AI 选号

    @MainActor
    func runAIPick() async {
        if aiLoading { return }
        aiLoading = true
        aiError = nil
        do {
            let pick = try await AISelector.pick(
                draws: draws,
                key: AppPref.aiKey,
                model: AppPref.aiModel
            )
            aiPick = pick
        } catch {
            aiError = (error as? AIError)?.errorDescription ?? "AI 选号失败，再试一次"
        }
        aiLoading = false
    }

    // MARK: - 缓存

    /// 断网时 30 秒后自动再试一次（不打扰用户）
    private func scheduleRetry() {
        guard retryCount < 3 else { return }
        retryCount += 1
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.refresh(silent: true)
        }
    }

    private func loadCache() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: cacheKey),
           let list = try? JSONDecoder().decode([Draw].self, from: data) {
            draws = list.sorted { $0.code > $1.code }
        }
        if let t = d.object(forKey: cacheTimeKey) as? Date {
            lastUpdated = t
        }
    }

    private func saveCache() {
        let d = UserDefaults.standard
        if let data = try? JSONEncoder().encode(draws) {
            d.set(data, forKey: cacheKey)
        }
        d.set(Date(), forKey: cacheTimeKey)
    }

    private func loadTickets() {
        if let data = UserDefaults.standard.data(forKey: ticketsKey),
           let list = try? JSONDecoder().decode([Ticket].self, from: data) {
            tickets = list
        }
    }

    private func saveTickets() {
        if let data = try? JSONEncoder().encode(tickets) {
            UserDefaults.standard.set(data, forKey: ticketsKey)
        }
    }
}
