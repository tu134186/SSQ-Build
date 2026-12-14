import Foundation
import Security

/// 本地偏好（UserDefaults）+ 敏感信息（Keychain）
enum AppPref {
    private static let d = UserDefaults.standard

    // 外观
    static var darkMode: Bool {
        get { d.bool(forKey: "dark_mode") }
        set { d.set(newValue, forKey: "dark_mode") }
    }

    /// 0.9 小 / 1.0 标准 / 1.12 大
    static var fontScale: Double {
        get { let v = d.double(forKey: "font_scale"); return v > 0 ? v : 1.0 }
        set { d.set(newValue, forKey: "font_scale") }
    }

    // 通知
    static var notifyDraw: Bool {
        get { d.bool(forKey: "notify_draw") }
        set { d.set(newValue, forKey: "notify_draw") }
    }

    static var notifyWin: Bool {
        get { d.bool(forKey: "notify_win") }
        set { d.set(newValue, forKey: "notify_win") }
    }

    /// 每月预算，0 = 不启用
    static var monthlyBudget: Int {
        get { d.integer(forKey: "monthly_budget") }
        set { d.set(max(0, newValue), forKey: "monthly_budget") }
    }

    // AI
    static var aiModel: String {
        get { d.string(forKey: "ai_model") ?? "deepseek-chat" }
        set { d.set(newValue, forKey: "ai_model") }
    }

    static var aiKey: String {
        get { Keychain.get("deepseek_api_key") ?? "" }
        set { Keychain.set(newValue, forKey: "deepseek_api_key") }
    }

    static var hasAIKey: Bool { !aiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

enum Keychain {
    static func set(_ value: String, forKey key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.tu.ssq",
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.tu.ssq",
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }
}

/// 号码导入导出的文本格式：每行一注  01,02,03,04,05,06|08|x2
enum TicketCodec {
    static func encode(_ tickets: [Ticket]) -> String {
        tickets.map { t in
            let reds = t.reds.map { String(format: "%02d", $0) }.joined(separator: ",")
            let note = t.note.isEmpty ? "" : "|" + t.note.replacingOccurrences(of: "|", with: " ")
            return "\(reds)|\(String(format: "%02d", t.blue))|x\(t.multiple)\(note)"
        }.joined(separator: "\n")
    }

    static func decode(_ text: String) -> [Ticket] {
        var out: [Ticket] = []
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let parts = line.components(separatedBy: "|")
            guard parts.count >= 2 else { continue }
            let reds = parts[0]
                .components(separatedBy: CharacterSet(charactersIn: ",， 、"))
                .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                .filter { $0 >= 1 && $0 <= 33 }
            guard reds.count == 6, let blue = Int(parts[1].trimmingCharacters(in: .whitespaces)),
                  blue >= 1 && blue <= 16 else { continue }
            var multiple = 1
            var note = "导入"
            if parts.count >= 3 {
                let third = parts[2].trimmingCharacters(in: .whitespaces)
                if third.lowercased().hasPrefix("x"), let m = Int(third.dropFirst()) {
                    multiple = max(1, min(99, m))
                } else if !third.isEmpty {
                    note = third
                }
            }
            if parts.count >= 4 {
                let f = parts[3].trimmingCharacters(in: .whitespaces)
                if !f.isEmpty { note = f }
            }
            out.append(Ticket(reds: reds.sorted(), blue: blue, note: note, multiple: multiple))
        }
        return out
    }
}
