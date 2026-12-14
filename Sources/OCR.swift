import Foundation
import Vision
import UIKit

/// 拍照/选图识别彩票号码
enum TicketOCR {

    static func recognize(_ image: UIImage, completion: @escaping (String) -> Void) {
        guard let cg = image.cgImage else {
            DispatchQueue.main.async { completion("") }
            return
        }
        let request = VNRecognizeTextRequest { req, _ in
            let lines = (req.results as? [VNRecognizedTextObservation])?
                .compactMap { $0.topCandidates(1).first?.string } ?? []
            let text = lines.joined(separator: "\n")
            DispatchQueue.main.async { completion(text) }
        }
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.usesLanguageCorrection = false

        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            try? handler.perform([request])
        }
    }

    /// 从识别文本里猜一注：6 红 + 1 蓝
    static func parse(_ text: String) -> (reds: [Int], blue: Int)? {
        let tokens = text
            .components(separatedBy: CharacterSet(charactersIn: " \n\t\r,，、|/+-—:："))
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }

        guard tokens.count >= 7 else { return nil }

        // 滑动窗口：连续 7 个数，前 6 个是 1-33 且不重复，第 7 个是 1-16
        var i = 0
        while i + 6 < tokens.count {
            let window = Array(tokens[i..<(i + 7)])
            let reds = Array(window.prefix(6))
            let blue = window[6]
            let uniqueReds = Set(reds)
            if uniqueReds.count == 6,
               reds.allSatisfy({ $0 >= 1 && $0 <= 33 }),
               blue >= 1 && blue <= 16 {
                return (reds.sorted(), blue)
            }
            i += 1
        }
        return nil
    }

    /// 认出任何号码（红球或蓝球），用于给用户手动挑
    static func allNumbers(_ text: String) -> [Int] {
        text.components(separatedBy: CharacterSet(charactersIn: " \n\t\r,，、|/+-—:："))
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            .filter { $0 >= 1 && $0 <= 33 }
    }
}
