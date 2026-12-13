import Foundation
import LocalAuthentication
import SwiftUI

/// 应用锁：Face ID / Touch ID
final class AppLock: ObservableObject {
    static let shared = AppLock()

    @Published var locked = false

    var enabled: Bool {
        UserDefaults.standard.bool(forKey: "app_lock")
    }

    func lockIfNeeded() {
        if enabled {
            locked = true
        }
    }

    /// 从后台回来时重新上锁
    func lockOnBackground() {
        if enabled {
            locked = true
        }
    }

    func unlock() {
        guard enabled else {
            locked = false
            return
        }
        let ctx = LAContext()
        ctx.localizedCancelTitle = "先不看"
        var error: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            // 设备没有录入面容/指纹时不要把人锁在外面
            locked = false
            return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "解锁双色球，查看开奖和号码") { ok, _ in
            DispatchQueue.main.async {
                if ok {
                    withAnimation(.easeOut(duration: 0.2)) {
                        self.locked = false
                    }
                }
            }
        }
    }
}

struct LockScreen: View {
    var onUnlock: () -> Void

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "faceid")
                    .font(.system(size: 46, weight: .light))
                    .foregroundColor(T.red)
                Text("双色球已锁定")
                    .font(F(17, .bold))
                    .foregroundColor(T.ink)
                Text("解锁后查看开奖和我的号码")
                    .font(F(12.5))
                    .foregroundColor(T.sub)
                Button(action: onUnlock) {
                    Text("面容解锁")
                        .font(F(14.5, .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 30)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(T.red))
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 6)
            }
        }
    }
}
