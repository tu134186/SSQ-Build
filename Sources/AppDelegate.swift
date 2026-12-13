import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        Notifier.shared.setup()
        return true
    }

    /// 长按 App 图标的快捷菜单
    func application(_ application: UIApplication,
                     performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        let map: [String: Int] = [
            "com.tu.ssq.latest": 0,
            "com.tu.ssq.history": 1,
            "com.tu.ssq.tickets": 2,
            "com.tu.ssq.stats": 3
        ]
        if let tab = map[shortcutItem.type] {
            UserDefaults.standard.set(tab, forKey: "pending_tab")
            NotificationCenter.default.post(name: .ssqShortcut, object: tab)
        }
        completionHandler(true)
    }
}

extension Notification.Name {
    static let ssqShortcut = Notification.Name("ssq.shortcut")
}
