import Foundation

struct DrawResponse: Codable {
    let state: Int
    let result: [Draw]?
    let message: String?
}

enum ApiError: LocalizedError {
    case cancelled
    case network(String)
    case badData(String)

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return nil
        case .network(let detail):
            return detail.isEmpty ? "网络连不上，检查一下网络再试" : "网络请求失败：\(detail)"
        case .badData(let detail):
            return detail.isEmpty ? "开奖数据读取失败，稍后再试" : "数据有问题：\(detail)"
        }
    }
}

enum Api {
    /// 中彩网官方开奖接口（中国福彩网数据）
    static func fetch(limit: Int = 100, page: Int = 1) async throws -> [Draw] {
        // 官方接口：翻到第 N 页时 issueCount 必须 >= N × pageSize，否则返回空
        let issueCount = max(limit, page * 100)
        var comp = URLComponents(string: "https://www.cwl.gov.cn/cwl_admin/front/cwlkj/search/kjxx/findDrawNotice")
        comp?.queryItems = [
            URLQueryItem(name: "name", value: "ssq"),
            URLQueryItem(name: "issueCount", value: "\(issueCount)"),
            URLQueryItem(name: "pageNo", value: "\(page)"),
            URLQueryItem(name: "pageSize", value: "100"),
            URLQueryItem(name: "systemType", value: "PC")
        ]
        guard let url = comp?.url else { throw ApiError.network("地址拼装失败") }

        var req = URLRequest(url: url)
        req.timeoutInterval = 30
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("https://www.cwl.gov.cn/", forHTTPHeaderField: "Referer")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 16_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.5 Mobile/15E148 Safari/604.1",
                     forHTTPHeaderField: "User-Agent")

        let data: Data
        let resp: URLResponse
        do {
            (data, resp) = try await URLSession.shared.data(for: req)
        } catch let e as URLError {
            if e.code == .cancelled {
                throw ApiError.cancelled
            }
            let map: [URLError.Code: String] = [
                .timedOut: "超时，网络有点慢",
                .notConnectedToInternet: "手机没有联网",
                .networkConnectionLost: "网络断开了一下",
                .cannotFindHost: "域名解析失败",
                .cannotConnectToHost: "连不上服务器",
                .secureConnectionFailed: "安全连接失败",
                .cancelled: "请求被取消"
            ]
            throw ApiError.network(map[e.code] ?? "错误码 \(e.code.rawValue)")
        } catch {
            throw ApiError.network("未知错误")
        }

        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            let hint = http.statusCode == 403 ? "被官方接口拦了一下，等 1 分钟再试"
                : (http.statusCode == 429 ? "请求太频繁，等 1 分钟再试" : "")
            throw ApiError.network("HTTP \(http.statusCode)\(hint.isEmpty ? "" : "，" + hint)")
        }

        guard let decoded = try? JSONDecoder().decode(DrawResponse.self, from: data),
              let list = decoded.result, !list.isEmpty else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw ApiError.badData(text.isEmpty ? "返回内容为空" : "返回格式变了")
        }
        return list
    }
}
