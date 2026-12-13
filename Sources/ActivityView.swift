import SwiftUI
import UIKit

/// 系统分享面板（存图、发微信、复制）
extension View {
    /// iOS 16 起账单页可以半屏弹出，内容少时不至于下面空一大片
    @ViewBuilder
    func adaptiveSheetHeight() -> some View {
        if #available(iOS 16.0, *) {
            presentationDetents([.medium, .large])
        } else {
            self
        }
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
