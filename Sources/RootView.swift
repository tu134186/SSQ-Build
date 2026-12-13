import SwiftUI

@main
struct SSQApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    @AppStorage("dark_mode") private var darkMode = false
    @AppStorage("font_scale") private var fontScaleValue = 1.0
    @ObservedObject private var appLock = AppLock.shared

    private var appearanceKey: String {
        "\(darkMode)-\(fontScaleValue)"
    }

    /// 四个页面常驻，只切显隐：切换不做动画，避免闪白/闪黑
    private func page<Content: View>(_ content: Content, _ tab: HomeTab) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(store.tab == tab ? 1 : 0)
            .allowsHitTesting(store.tab == tab)
            .accessibilityHidden(store.tab != tab)
    }

    var body: some View {
        ZStack(alignment: .top) {
            T.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                ZStack {
                    page(LatestView(), .latest)
                    page(HistoryView(), .history)
                    page(TicketsView(), .tickets)
                    page(StatsView(), .stats)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                BottomBar()
            }

            if let toast = store.toast {
                Text(toast)
                    .font(F(13, .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.black.opacity(0.82)))
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .id(appearanceKey)
        .environmentObject(store)
        .overlay {
            if appLock.locked {
                LockScreen { appLock.unlock() }
                    .transition(.opacity)
                    .zIndex(50)
            }
        }
        .preferredColorScheme(darkMode ? .dark : .light)
        .onAppear {
            appLock.lockIfNeeded()
            Notifier.shared.setup()
            Notifier.shared.syncDrawReminders(enabled: AppPref.notifyDraw)
            Task { await store.refresh(silent: true) }
        }
        .onReceive(Timer.publish(every: 180, on: .main, in: .common).autoconnect()) { _ in
            Task { await store.refresh(silent: true) }
        }
        .onChange(of: phase) { newPhase in
            if newPhase == .background {
                appLock.lockOnBackground()
            }
            if newPhase == .active {
                Task { await store.refresh(silent: true) }
            }
        }
        .onChange(of: store.toast) { value in
            guard let v = value else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                if store.toast == v {
                    withAnimation { store.toast = nil }
                }
            }
        }
    }
}

// MARK: - 底栏

private struct BarItem: Identifiable {
    let id: Int
    let tab: HomeTab
    let icon: String
    let name: String
}

struct BottomBar: View {
    @EnvironmentObject var store: Store

    private let items: [BarItem] = [
        BarItem(id: 0, tab: .latest, icon: "circle.grid.2x2.fill", name: "开奖"),
        BarItem(id: 1, tab: .history, icon: "list.bullet", name: "历史"),
        BarItem(id: 2, tab: .tickets, icon: "ticket.fill", name: "我的号码"),
        BarItem(id: 3, tab: .stats, icon: "chart.bar.fill", name: "统计")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                Button {
                    store.tab = item.tab
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(F(19, .semibold))
                        Text(item.name)
                            .font(F(10, .semibold))
                    }
                    .foregroundColor(store.tab == item.tab ? T.red : T.faint)
                    .animation(.easeInOut(duration: 0.12), value: store.tab)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background(
            T.card
                .overlay(
                    Rectangle()
                        .fill(T.line)
                        .frame(height: 1),
                    alignment: .top
                )
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

// MARK: - 通用头部 / 按钮

struct PageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    let trailing: Trailing

    init(_ title: String, subtitle: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(F(25, .heavy))
                    .foregroundColor(T.ink)
                Text(subtitle)
                    .font(F(12, .medium))
                    .foregroundColor(T.sub)
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(T.bg)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(_ title: String, subtitle: String) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

struct RefreshButton: View {
    @EnvironmentObject var store: Store
    @State private var spinning = false

    var body: some View {
        Button {
            Task { await store.refresh() }
        } label: {
            Image(systemName: "arrow.clockwise")
                .font(F(15, .bold))
                .foregroundColor(T.red)
                .rotationEffect(Angle(degrees: spinning ? 360 : 0))
                .frame(width: 38, height: 38)
                .background(Circle().fill(T.card))
                .overlay(Circle().strokeBorder(T.line, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
        .disabled(store.loading)
        .onChange(of: store.loading) { loading in
            if loading {
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                    spinning = true
                }
            } else {
                withAnimation(.linear(duration: 0.2)) {
                    spinning = false
                }
            }
        }
    }
}

struct ErrorBar: View {
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(F(12))
            Text(text)
                .font(F(12.5, .medium))
            Spacer()
        }
        .foregroundColor(Color(red: 0.65, green: 0.38, blue: 0.05))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(red: 0.996, green: 0.965, blue: 0.90))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct FooterNote: View {
    @EnvironmentObject var store: Store

    private var updatedText: String {
        guard let d = store.lastUpdated else { return "还没有更新过" }
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return "更新于 " + f.string(from: d)
    }

    var body: some View {
        VStack(spacing: 4) {
            Text("数据来源：中国福利彩票发行管理中心")
            Text(updatedText)
        }
        .font(F(11))
        .foregroundColor(T.faint)
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }
}
