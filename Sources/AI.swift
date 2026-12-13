import Foundation

struct AIPick {
    let reds: [Int]
    let blue: Int
    let reason: String
}

enum AIError: LocalizedError {
    case noKey
    case network(String)
    case badReply(String)

    var errorDescription: String? {
        switch self {
        case .noKey: return "还没有填 DeepSeek API Key，去设置里填一下"
        case .network(let m): return m
        case .badReply(let m): return m
        }
    }
}

enum AISelector {

    /// 把最近若干期的号码压成一段统计，喂给模型
    static func summary(_ draws: [Draw], count: Int = 50) -> String {
        let list = Array(draws.prefix(count))
        guard !list.isEmpty else { return "暂无历史数据" }

        var redCount: [Int: Int] = [:]
        var blueCount: [Int: Int] = [:]
        for d in list {
            for r in d.reds { redCount[r, default: 0] += 1 }
            blueCount[d.blueNum, default: 0] += 1
        }
        let redOmit = omission(list, blue: false)
        let blueOmit = omission(list, blue: true)

        let hotRed = redCount.sorted { $0.value > $1.value }.prefix(8)
            .map { "\(String(format: "%02d", $0.key))×\($0.value)" }.joined(separator: " ")
        let coldRed = Array(1...33)
            .sorted { (redCount[$0] ?? 0) < (redCount[$1] ?? 0) }
            .prefix(8)
            .map { String(format: "%02d", $0) }
            .joined(separator: " ")
        let hotBlue = blueCount.sorted { $0.value > $1.value }.prefix(5)
            .map { "\(String(format: "%02d", $0.key))×\($0.value)" }.joined(separator: " ")
        let bigOmitRed = redOmit.sorted { $0.value > $1.value }.prefix(8)
            .map { "\(String(format: "%02d", $0.key))隔\($0.value)期" }.joined(separator: " ")
        let bigOmitBlue = blueOmit.sorted { $0.value > $1.value }.prefix(5)
            .map { "\(String(format: "%02d", $0.key))隔\($0.value)期" }.joined(separator: " ")

        var oddEven = (0, 0)
        var bigSmall = (0, 0)
        for d in list {
            for r in d.reds {
                if r % 2 == 1 { oddEven.0 += 1 } else { oddEven.1 += 1 }
                if r >= 17 { bigSmall.0 += 1 } else { bigSmall.1 += 1 }
            }
        }

        let recent = list.prefix(10).map { d in
            "\(d.code): " + d.reds.map { String(format: "%02d", $0) }.joined(separator: ",")
                + " + " + String(format: "%02d", d.blueNum)
        }.joined(separator: "\n")

        return """
        样本：最近 \(list.count) 期双色球。
        红球热号（出现次数）：\(hotRed)
        红球冷号（出现最少）：\(coldRed)
        红球当前遗漏（多少期没出）：\(bigOmitRed)
        蓝球热号：\(hotBlue)
        蓝球当前遗漏：\(bigOmitBlue)
        红球奇偶比：奇 \(oddEven.0) / 偶 \(oddEven.1)
        红球大小比：大(17-33) \(bigSmall.0) / 小(1-16) \(bigSmall.1)
        最近 10 期：
        \(recent)
        """
    }

    static func pick(draws: [Draw], key: String, model: String) async throws -> AIPick {
        let apiKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else { throw AIError.noKey }

        let data = summary(draws)

        let system = """
        你是双色球选号助手。用户会给你最近若干期的统计。请给出 1 注双色球号码：6 个不重复红球（1-33）+ 1 个蓝球（1-16）。
        你可以参考热号、冷号、遗漏、奇偶和大小搭配，让号码看起来有依据，但必须明白开奖是随机的。
        只输出一个 JSON 对象，不要 markdown 代码块，不要解释。所有号码用纯数字，不要带前导零，不要写成字符串。
        格式示例：
        {"red":[3,11,17,22,28,33],"blue":8,"reason":"冷热搭配，奇偶均衡"}
        """

        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": data + "\n\n请给出一注号码。"]
            ],
            "temperature": 1.0,
            "max_tokens": 400,
            "response_format": ["type": "json_object"]
        ]

        guard let url = URL(string: "https://api.deepseek.com/chat/completions") else {
            throw AIError.network("地址错误")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer " + apiKey, forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let respData: Data
        let resp: URLResponse
        do {
            (respData, resp) = try await URLSession.shared.data(for: req)
        } catch {
            throw AIError.network("连不上 DeepSeek，检查网络再试")
        }

        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            let text = String(data: respData, encoding: .utf8) ?? ""
            if http.statusCode == 401 {
                throw AIError.badReply("API Key 不对，去设置里重新填")
            }
            if http.statusCode == 402 {
                throw AIError.badReply("DeepSeek 账户余额不足，去开放平台充点钱")
            }
            throw AIError.badReply("DeepSeek 返回错误 \(http.statusCode) \(text.prefix(60))")
        }

        guard let obj = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
              let choices = obj["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AIError.badReply("AI 没有返回内容，再试一次")
        }

        // 留一份原始返回，出错时方便排查
        UserDefaults.standard.set(content, forKey: "ai_last_raw")

        if let pick = parse(content) {
            return pick
        }
        let preview = content.replacingOccurrences(of: "\n", with: " ")
        throw AIError.badReply("AI 返回的号码看不懂，再试一次（返回内容：" + String(preview.prefix(60)) + "）")
    }

    static func parse(_ content: String) -> AIPick? {
        guard let jsonText = extractJSON(content),
              let data = jsonText.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        var reds: [Int] = []
        var blue: Int?
        var reason = "AI 参考选号"

        if let r = obj["red"] { reds = parseReds(r) }
        if let b = intValue(obj["blue"]) { blue = b }
        if let rs = obj["reason"] as? String, !rs.isEmpty { reason = rs }

        // 字段名不标准时，按名字模糊找
        if reds.count != 6 || blue == nil {
            for (k, v) in obj {
                let lk = k.lowercased()
                if reds.count != 6, lk.contains("red") { reds = parseReds(v) }
                if blue == nil, lk.contains("blue") { blue = intValue(v) }
            }
        }

        // 再不行就深挖所有值
        if reds.count != 6 || blue == nil {
            let all = flatten(obj, depth: 0)
            if reds.count != 6 {
                for v in all {
                    let r = parseReds(v)
                    if r.count == 6 { reds = r; break }
                }
            }
            if blue == nil {
                for v in all {
                    if let b = intValue(v), b >= 1, b <= 16 { blue = b; break }
                }
            }
        }

        let unique = Array(Set(reds.filter { $0 >= 1 && $0 <= 33 })).sorted()
        guard unique.count == 6, let b = blue, b >= 1, b <= 16 else { return nil }
        return AIPick(reds: unique, blue: b, reason: reason)
    }

    static func parseReds(_ any: Any) -> [Int] {
        if let arr = any as? [Any] {
            let nums = arr.compactMap { intValue($0) }.filter { $0 >= 1 && $0 <= 33 }
            return Array(Set(nums))
        }
        if let s = any as? String {
            let parts = s.components(separatedBy: CharacterSet(charactersIn: ",，、|/ 　"))
            let nums = parts.compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                .filter { $0 >= 1 && $0 <= 33 }
            return Array(Set(nums))
        }
        return []
    }

    static func intValue(_ any: Any?) -> Int? {
        guard let any = any else { return nil }
        if let i = any as? Int { return i }
        if let n = any as? NSNumber { return n.intValue }
        if let d = any as? Double { return Int(d) }
        if let s = any as? String { return Int(s.trimmingCharacters(in: .whitespaces)) }
        return nil
    }

    static func flatten(_ obj: [String: Any], depth: Int) -> [Any] {
        if depth > 3 { return [] }
        var out: [Any] = []
        for (_, v) in obj {
            if let d = v as? [String: Any] {
                out.append(contentsOf: flatten(d, depth: depth + 1))
            } else if let a = v as? [Any] {
                out.append(a)
            } else {
                out.append(v)
            }
        }
        return out
    }

    static func extractJSON(_ text: String) -> String? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end else {
            return nil
        }
        return String(text[start...end])
    }
}

/// 某个号码当前遗漏了多少期
func omission(_ draws: [Draw], blue: Bool) -> [Int: Int] {
    var map: [Int: Int] = [:]
    for (i, d) in draws.enumerated() {
        let nums = blue ? [d.blueNum] : d.reds
        for n in nums where map[n] == nil {
            map[n] = i
        }
    }
    return map
}

enum Lottery {
    /// 从 n 个里选 k 个的所有组合
    static func combinations(_ arr: [Int], _ k: Int) -> [[Int]] {
        guard k > 0, arr.count >= k else { return [] }
        var result: [[Int]] = []
        var cur: [Int] = []
        func dfs(_ start: Int) {
            if cur.count == k {
                result.append(cur)
                return
            }
            var i = start
            while i < arr.count {
                cur.append(arr[i])
                dfs(i + 1)
                cur.removeLast()
                i += 1
            }
        }
        dfs(0)
        return result
    }

    /// 复式注数
    static func betCount(reds: Int, blues: Int) -> Int {
        guard reds >= 6, blues >= 1 else { return 0 }
        var c = 1
        for i in 0..<6 {
            c = c * (reds - i) / (i + 1)
        }
        return c * blues
    }
}
