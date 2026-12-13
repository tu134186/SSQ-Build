import Foundation

struct Prize: Codable, Identifiable {
    let type: Int
    let typenum: String
    let typemoney: String
    var id: Int { type }
    var num: Int { Int(typenum) ?? 0 }
    var money: Int { Int(typemoney) ?? 0 }

    var levelName: String {
        switch type {
        case 1: return "一等奖"
        case 2: return "二等奖"
        case 3: return "三等奖"
        case 4: return "四等奖"
        case 5: return "五等奖"
        case 6: return "六等奖"
        default: return "其他"
        }
    }
}

struct Draw: Codable, Identifiable {
    let code: String
    let date: String
    let red: String
    let blue: String
    let poolmoney: String?
    let sales: String?
    let content: String?
    let prizegrades: [Prize]?
    let detailsLink: String?

    var id: String { code }

    var reds: [Int] {
        red.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
    }

    var blueNum: Int { Int(blue) ?? 0 }

    /// 2026-12-10(四) -> 2026-12-10
    var dateText: String {
        guard let i = date.firstIndex(of: "(") else { return date }
        return String(date[date.startIndex..<i])
    }

    /// 2026-12-10(四) -> 四
    var weekday: String {
        guard let i = date.firstIndex(of: "("),
              let j = date.firstIndex(of: ")"), i < j else { return "" }
        return String(date[date.index(after: i)..<j])
    }

    /// 12-10
    var shortDate: String {
        let d = dateText
        guard d.count >= 10 else { return d }
        let idx = d.index(d.startIndex, offsetBy: 5)
        return String(d[idx...])
    }

    /// 2026-12-10 周四
    var dateLine: String {
        weekday.isEmpty ? dateText : dateText + " 周" + weekday
    }

    /// 12-10 周四
    var shortDateLine: String {
        weekday.isEmpty ? shortDate : shortDate + " 周" + weekday
    }

    var poolMoney: Int { Int(poolmoney ?? "") ?? 0 }
    var salesMoney: Int { Int(sales ?? "") ?? 0 }

    func prize(level: Int) -> Prize? {
        (prizegrades ?? []).first { $0.type == level }
    }
}

/// 一条中奖记录
struct WinRecord: Codable, Identifiable {
    var code: String
    var money: Int
    var date: Date
    var claimed: Bool = false

    var id: String { code }

    /// 兑奖截止日：开奖后 60 天
    var deadline: Date {
        Calendar.current.date(byAdding: .day, value: 60, to: date) ?? date
    }

    /// 还剩几天（按自然日算）
    var daysLeft: Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let end = cal.startOfDay(for: deadline)
        return cal.dateComponents([.day], from: today, to: end).day ?? 0
    }

    var expired: Bool { daysLeft < 0 }
}

/// 自己买的一注
struct Ticket: Codable, Identifiable {
    var id: UUID = UUID()
    var reds: [Int]
    var blue: Int
    var note: String = ""
    var createdAt: Date = Date()
    /// 买了几倍（2 元一注 × 倍数）
    var multiple: Int = 1
    /// 期号 -> 这一注在该期中到的固定奖金（已乘倍数）
    var history: [String: WinRecord] = [:]

    init(id: UUID = UUID(),
         reds: [Int],
         blue: Int,
         note: String = "",
         createdAt: Date = Date(),
         multiple: Int = 1,
         history: [String: WinRecord] = [:]) {
        self.id = id
        self.reds = reds
        self.blue = blue
        self.note = note
        self.createdAt = createdAt
        self.multiple = multiple
        self.history = history
    }

    // 兼容旧版本缓存（没有 multiple / history 字段）
    enum CodingKeys: String, CodingKey {
        case id, reds, blue, note, createdAt, multiple, history
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        reds = try c.decodeIfPresent([Int].self, forKey: .reds) ?? []
        blue = try c.decodeIfPresent(Int.self, forKey: .blue) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        multiple = try c.decodeIfPresent(Int.self, forKey: .multiple) ?? 1
        if let new = try? c.decode([String: WinRecord].self, forKey: .history) {
            history = new
        } else if let old = try? c.decode([String: Int].self, forKey: .history) {
            // 旧版本只存了金额，日期按今天补上
            history = old.mapValues { WinRecord(code: "", money: $0, date: Date()) }
        } else {
            history = [:]
        }
        // 旧数据没有 code，用字典 key 补齐
        var fixed = history
        for (k, v) in history where v.code.isEmpty {
            fixed[k] = WinRecord(code: k, money: v.money, date: v.date, claimed: v.claimed)
        }
        history = fixed
    }

    var key: String { reds.map { String($0) }.joined(separator: ",") + "|\(blue)" }
    var cost: Int { 2 * max(1, multiple) }
    var totalWon: Int { history.values.reduce(0) { $0 + $1.money } }
}

/// 一注对上一期开奖的命中情况
struct HitInfo {
    let redHits: Int
    let blueHit: Bool
    let level: Int        // 0 表示没中奖，1..6 对应等奖
    let fixedMoney: Int   // 固定奖金额，浮动奖为 0

    var levelName: String {
        switch level {
        case 1: return "一等奖"
        case 2: return "二等奖"
        case 3: return "三等奖"
        case 4: return "四等奖"
        case 5: return "五等奖"
        case 6: return "六等奖"
        default: return "未中奖"
        }
    }

    var isWinner: Bool { level > 0 }

    var summary: String {
        if level > 0 {
            return "中 \(redHits) 红\(blueHit ? " 1 蓝" : "") · \(levelName)"
        }
        if redHits == 0 && !blueHit {
            return "没中"
        }
        return "中 \(redHits) 红\(blueHit ? " 1 蓝" : "") · 没中奖"
    }
}

enum Judge {
    /// 双色球中奖规则
    static func hit(ticket: Ticket, draw: Draw) -> HitInfo {
        let reds = Set(ticket.reds)
        let drawReds = Set(draw.reds)
        let redHits = reds.intersection(drawReds).count
        let blueHit = ticket.blue == draw.blueNum

        var level = 0
        var money = 0
        switch (redHits, blueHit) {
        case (6, true): level = 1; money = 0
        case (6, false): level = 2; money = 0
        case (5, true): level = 3; money = 3000
        case (5, false), (4, true): level = 4; money = 200
        case (4, false), (3, true): level = 5; money = 10
        case (2, true), (1, true), (0, true): level = 6; money = 5
        default: level = 0; money = 0
        }
        return HitInfo(redHits: redHits, blueHit: blueHit, level: level, fixedMoney: money)
    }
}

enum DrawSchedule {
    static var shanghai: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        return c
    }

    /// 双色球：每周二、四、日 21:15 开奖
    static func nextDraw(after now: Date = Date()) -> Date {
        let cal = shanghai
        let targets = [1, 3, 5] // 1=周日 3=周二 5=周四
        for offset in 0...8 {
            guard let day = cal.date(byAdding: .day, value: offset, to: now) else { continue }
            let wd = cal.component(.weekday, from: day)
            if targets.contains(wd) {
                var comp = cal.dateComponents([.year, .month, .day], from: day)
                comp.hour = 21
                comp.minute = 15
                comp.second = 0
                if let t = cal.date(from: comp), t > now {
                    return t
                }
            }
        }
        return now.addingTimeInterval(86400)
    }

    /// 最近一次已经开奖的时间点（用于判断数据是否该更新了）
    static func lastDrawTime(before now: Date = Date()) -> Date {
        let cal = shanghai
        let targets = [1, 3, 5]
        for offset in 0...8 {
            guard let day = cal.date(byAdding: .day, value: -offset, to: now) else { continue }
            let wd = cal.component(.weekday, from: day)
            if targets.contains(wd) {
                var comp = cal.dateComponents([.year, .month, .day], from: day)
                comp.hour = 21
                comp.minute = 15
                comp.second = 0
                if let t = cal.date(from: comp), t <= now {
                    return t
                }
            }
        }
        return now.addingTimeInterval(-86400)
    }

    static func weekdayName(_ date: Date) -> String {
        let cal = shanghai
        let wd = cal.component(.weekday, from: date)
        let names = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        return names[max(0, min(6, wd - 1))]
    }

    static func dateTimeText(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 HH:mm"
        return f.string(from: date)
    }
}

// MARK: - 春节休市

enum Holiday {
    private static var gregorian: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        return c
    }

    private static var chinese: Calendar {
        var c = Calendar(identifier: .chinese)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        return c
    }

    private static var cachedFestivals: [Date] = []
    private static var cachedYear: Int = -1

    /// 找出 date 附近（前 40 天 ~ 后 400 天）所有的农历正月初一
    /// 结果按公历年缓存（倒计时每秒刷新，不能每次都遍历 440 天）
    static func springFestivals(around date: Date = Date()) -> [Date] {
        let y = gregorian.component(.year, from: date)
        if cachedYear == y && !cachedFestivals.isEmpty {
            return cachedFestivals
        }
        var out: [Date] = []
        let cal = gregorian
        guard var d = cal.date(byAdding: .day, value: -40, to: date),
              let end = cal.date(byAdding: .day, value: 400, to: date) else { return [] }
        while d < end {
            let c = chinese.dateComponents([.month, .day], from: d)
            if c.month == 1 && c.day == 1 {
                out.append(d)
            }
            guard let next = cal.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        cachedFestivals = out
        cachedYear = y
        return out
    }

    /// 春节休市：除夕 ~ 正月初八
    static func springBreakRange(around date: Date = Date()) -> (Date, Date)? {
        let cal = gregorian
        for s in springFestivals(around: date) {
            guard let start = cal.date(byAdding: .day, value: -1, to: s),
                  let end = cal.date(byAdding: .day, value: 7, to: s) else { continue }
            if date >= cal.startOfDay(for: start) && date <= cal.startOfDay(for: end) {
                return (start, end)
            }
        }
        return nil
    }

    static func isSpringBreak(_ date: Date = Date()) -> Bool {
        springBreakRange(around: date) != nil
    }

    /// 下一次休市开始日（用于提醒）
    static func nextBreakStart(after date: Date = Date()) -> Date? {
        let cal = gregorian
        for s in springFestivals(around: date) {
            if let start = cal.date(byAdding: .day, value: -1, to: s), start > date {
                return cal.startOfDay(for: start)
            }
        }
        return nil
    }

    static func text(_ d: Date) -> String {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f.string(from: d)
    }
}
