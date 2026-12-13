import Foundation

struct DrawResponse: Codable {
    let state: Int
    let result: [Draw]?
    let message: String?
}

enum ApiError: LocalizedError {
    case network
    case badData

    var errorDescription: String? {
        switch self {
        case .network: return "网络连不上，检查一下网络再试"
        case .badData: return "开奖数据读取失败，稍后再试"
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
        guard let url = comp?.url else { throw ApiError.network }

        var req = URLRequest(url: url)
        req.timeoutInterval = 18
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("https://www.cwl.gov.cn/", forHTTPHeaderField: "Referer")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 16_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.5 Mobile/15E148 Safari/604.1",
                     forHTTPHeaderField: "User-Agent")

        let data: Data
        let resp: URLResponse
        do {
            (data, resp) = try await URLSession.shared.data(for: req)
        } catch {
            throw ApiError.network
        }

        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw ApiError.network
        }

        guard let decoded = try? JSONDecoder().decode(DrawResponse.self, from: data),
              let list = decoded.result, !list.isEmpty else {
            throw ApiError.badData
        }
        return list
    }
}
