import SwiftUI
import CoreMotion
import UIKit

// MARK: - 撒花

struct ConfettiView: View {
    @State private var animate = false

    private let colors: [Color] = [
        T.red, T.gold, T.blue, .white, Color(hex: 0xFF8A65), Color(hex: 0x81C784)
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(0..<36, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(colors[i % colors.count])
                        .frame(width: 7, height: 11)
                        .rotationEffect(.degrees(animate ? Double.random(in: 180...540) : 0))
                        .position(
                            x: CGFloat.random(in: 0...max(1, geo.size.width)),
                            y: animate ? geo.size.height + 40 : -30
                        )
                        .animation(
                            .linear(duration: Double.random(in: 1.4...2.6))
                                .repeatForever(autoreverses: false)
                                .delay(Double.random(in: 0...1.2)),
                            value: animate
                        )
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear { animate = true }
    }
}

enum Haptics {
    static func success() {
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.success)
    }

    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

// MARK: - 摇一摇

final class ShakeDetector: ObservableObject {
    @Published var shook = false
    private let manager = CMMotionManager()
    private var lastShake: TimeInterval = 0

    func start() {
        guard manager.isAccelerometerAvailable else { return }
        manager.accelerometerUpdateInterval = 0.12
        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let d = data else { return }
            let force = sqrt(d.acceleration.x * d.acceleration.x
                             + d.acceleration.y * d.acceleration.y
                             + d.acceleration.z * d.acceleration.z)
            let now = Date().timeIntervalSince1970
            if force > 2.4, now - self.lastShake > 1.2 {
                self.lastShake = now
                self.shook.toggle()
            }
        }
    }

    func stop() {
        manager.stopAccelerometerUpdates()
    }
}
