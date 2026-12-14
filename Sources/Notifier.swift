import Foundation
import UserNotifications

/// 本地通知：开奖提醒（每周二四日 21:20）、中奖提醒、兑奖期限提醒
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    private let drawIDs = ["ssq.draw.sun", "ssq.draw.tue", "ssq.draw.thu"]
    private let winID = "ssq.win"
    private let claimID = "ssq.claim"
    private let holidayID = "ssq.holiday"
    private let buyID = "ssq.buy"

    func setup() {
        UNUserNotificationCenter.current().delegate = self
    }

    func requestPermission(_ done: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async { done?(granted) }
        }
    }

    func syncDrawReminders(enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: drawIDs)
        guard enabled else { return }
        // 1=周日 3=周二 5=周四
        let days = [(1, "周日"), (3, "周二"), (5, "周四")]
        for (weekday, name) in days {
            let content = UNMutableNotificationContent()
            content.title = "今晚双色球开奖"
            content.body = "\(name) 21:15 开奖，21:20 后打开就能看到号码。"
            content.sound = .default
            var comp = DateComponents()
            comp.weekday = weekday
            comp.hour = 21
            comp.minute = 20
            let trigger = UNCalendarNotificationTrigger(dateMatching: comp, repeats: true)
            let req = UNNotificationRequest(
                identifier: "ssq.draw.\(weekday)",
                content: content,
                trigger: trigger
            )
            center.add(req)
        }
    }

    /// 本期中奖提醒（有中奖才发）
    func postWin(draw: Draw, winners: [(Ticket, HitInfo)]) {
        guard !winners.isEmpty else { return }
        let money = winners.reduce(0) { $0 + $1.1.fixedMoney * $1.0.multiple }
        let best = winners.min { $0.1.level < $1.1.level }

        let content = UNMutableNotificationContent()
        content.title = "你的号码中奖了"
        var body = "第 \(draw.code) 期：\(winners.count) 注中奖"
        if let best = best {
            body += "，最高\(best.1.levelName)"
        }
        if money > 0 {
            body += "，固定奖金约 \(money) 元"
        }
        content.body = body + "。点开看看。"
        content.sound = .default
        let req = UNNotificationRequest(identifier: winID, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    /// 兑奖期限提醒（中奖后 55 天）
    func scheduleClaimReminder(days: Int = 55) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [claimID])
        let content = UNMutableNotificationContent()
        content.title = "别忘了兑奖"
        content.body = "你中奖的号码快到最后兑奖期限了（中奖后 60 天内），记得去彩票店兑。"
        content.sound = .default
        guard let date = Calendar.current.date(byAdding: .day, value: days, to: Date()) else { return }
        var comp = Calendar.current.dateComponents([.year, .month, .day], from: date)
        comp.hour = 10
        comp.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: comp, repeats: false)
        center.add(UNNotificationRequest(identifier: claimID, content: content, trigger: trigger))
    }

    /// 休市提醒：休市前一天 20:00
    func syncHolidayReminder(enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [holidayID])
        guard enabled, let start = Holiday.nextBreakStart() else { return }
        guard let fire = Calendar.current.date(byAdding: .day, value: -1, to: start) else { return }
        var comp = Calendar.current.dateComponents([.year, .month, .day], from: fire)
        comp.hour = 20
        comp.minute = 0

        let content = UNMutableNotificationContent()
        content.title = "明天起春节休市"
        content.body = "双色球 \(Holiday.text(start)) 开始休市，正月初九开市，这段时间不用等开奖。"
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: comp, repeats: false)
        center.add(UNNotificationRequest(identifier: holidayID, content: content, trigger: trigger))
    }

    func clearWinReminders() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [winID, claimID])
    }

    // 前台也把通知显示出来
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
