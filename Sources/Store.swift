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

    private let cacheKey = "ssq_draws_v1"
    private let cacheTimeKey = "ssq_draws_time_v1"
    private let ticketsKey = "ssq_tickets_v1"

    init() {
        loadCache()
        loadTickets()
    }

    // MARK: - 数据

    var latest: Draw? { draws.first }

    var nextDrawDate: Date { DrawSchedule.nextDraw() }

    /// 该出新一期了吗？（最近一次开奖时间已过，但最新数据的日期还没到）
    var shouldHaveNewDraw: Bool {
        guard let latest = latest else { return false }
        let lastTime = DrawSchedule.lastDrawTime()
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "yyyy-MM-dd"
        let lastDay = f.string(from: lastTime)
        // 最新一期开奖日比最近一次开奖日早，说明新一期还没刷出来
        return latest.dateText < lastDay
    }

    @MainActor
    func refresh(silent: Bool = false) async {
        if loading { return }
        loading = true
        do {
            let list = try await Api.fetch(limit: 100)
            var map: [String: Draw] = [:]
            for d in list { map[d.code] = d }
            for d in draws where map[d.code] == nil { map[d.code] = d }
            draws = map.values.sorted { $0.code > $1.code }
            lastUpdated = Date()
            errorText = nil
            saveCache()
        } catch {
            if !silent || draws.isEmpty {
                errorText = (error as? ApiError)?.errorDescription ?? "刷新失败，稍后再试"
            }
        }
        loading = false
    }

    // MARK: - 我的号码

    func addTicket(reds: [Int], blue: Int, note: String = "") {
        let t = Ticket(reds: reds.sorted(), blue: blue, note: note)
        if tickets.contains(where: { $0.reds.sorted() == t.reds && $0.blue == t.blue }) {
            toast = "这注号码已经有了"
            return
        }
        tickets.insert(t, at: 0)
        saveTickets()
        toast = "已保存 1 注"
    }

    func deleteTicket(_ t: Ticket) {
        tickets.removeAll { $0.id == t.id }
        saveTickets()
    }

    func deleteTickets(at offsets: IndexSet) {
        tickets.remove(atOffsets: offsets)
        saveTickets()
    }

    func hit(for t: Ticket) -> HitInfo? {
        guard let d = latest else { return nil }
        return Judge.hit(ticket: t, draw: d)
    }

    /// 所有号码的汇总：中奖注数 / 总共花了多少 / 中了多少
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
                s.totalMoney += h.fixedMoney
                if s.bestLevel == 0 || h.level < s.bestLevel { s.bestLevel = h.level }
            }
        }
        return s
    }

    // MARK: - 缓存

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
