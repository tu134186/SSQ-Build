import SwiftUI
import UserNotifications

@main
struct SSQApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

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
    @State private var showWinResult = false
    @State private var visitedTabs: Set<HomeTab> = [.latest]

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
                    if visitedTabs.contains(.latest) || store.tab == .latest { page(LatestView(), .latest) }
                    if visitedTabs.contains(.history) || store.tab == .history { page(HistoryView(), .history) }
                    if visitedTabs.contains(.tickets) || store.tab == .tickets { page(TicketsView(), .tickets) }
                    if visitedTabs.contains(.stats) || store.tab == .stats { page(StatsView(), .stats) }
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
            applyPendingTab()
            checkNewDraw()
            Notifier.shared.setup()
            Notifier.shared.syncDrawReminders(enabled: AppPref.notifyDraw)
            Notifier.shared.syncHolidayReminder(enabled: UserDefaults.standard.bool(forKey: "notify_holiday"))
            checkNotifyPermission()
            Task { await store.refresh(silent: true) }
        }
        .onReceive(Timer.publish(every: 180, on: .main, in: .common).autoconnect()) { _ in
            Task { await store.refresh(silent: true) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .ssqShortcut)) { note in
            if let tab = note.object as? Int, let t = HomeTab(rawValue: tab) {
                store.tab = t
            }
        }
        .onChange(of: store.latest?.code) { _ in
            checkNewDraw()
        }
        .onChange(of: store.tab) { t in
            visitedTabs.insert(t)
        }
        .sheet(isPresented: $showWinResult) {
            WinResultSheet { showWinResult = false }.environmentObject(store)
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

extension RootView {
    /// 处理长按图标快捷菜单带过来的目标页
    fileprivate func applyPendingTab() {
        let d = UserDefaults.standard
        guard d.object(forKey: "pending_tab") != nil else { return }
        let v = d.integer(forKey: "pending_tab")
        if let t = HomeTab(rawValue: v) {
            store.tab = t
        }
        d.removeObject(forKey: "pending_tab")
    }

    /// 用户开了提醒但系统权限被关时提示一次
    fileprivate func checkNotifyPermission() {
        guard UserDefaults.standard.bool(forKey: "notify_draw") ||
              UserDefaults.standard.bool(forKey: "notify_win") else { return }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            guard settings.authorizationStatus == .denied else { return }
            DispatchQueue.main.async {
                store.toast = "通知权限被系统关闭了，提醒可能收不到"
            }
        }
    }

    /// 新一期开奖 + 自己中奖时，自动弹结果
    fileprivate func checkNewDraw() {
        guard let code = store.latest?.code else { return }
        let key = "last_seen_draw"
        let seen = UserDefaults.standard.string(forKey: key)
        if let seen = seen, seen != code, store.summary.totalWinner > 0 {
            showWinResult = true
        }
        UserDefaults.standard.set(code, forKey: key)
    }
}

// MARK: - 中奖结果弹窗

struct WinResultSheet: View {
    @EnvironmentObject var store: Store
    let onClose: () -> Void

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()
            VStack(spacing: 14) {
                Text("🎉")
                    .font(.system(size: 42))
                Text("你的号码中奖了")
                    .font(F(21, .heavy))
                    .foregroundColor(T.ink)
                if let d = store.latest {
                    Text("第 \(d.code) 期")
                        .font(F(12.5))
                        .foregroundColor(T.sub)
                }

                let s = store.summary
                VStack(spacing: 5) {
                    Text("\(s.totalWinner) 注中奖")
                        .font(F(17, .bold))
                        .foregroundColor(T.gold)
                    Text("固定奖金共 \(s.totalMoney) 元")
                        .font(F(13))
                        .foregroundColor(T.sub)
                    if s.bestLevel > 0 {
                        Text("最好成绩：" + levelName(s.bestLevel))
                            .font(F(11.5, .semibold))
                            .foregroundColor(T.gold.opacity(0.9))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(T.gold.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text("记得开奖后 60 天内去彩票店兑奖")
                    .font(F(11))
                    .foregroundColor(T.faint)

                Button {
                    store.tab = .tickets
                    onClose()
                } label: {
                    Text("看看是哪几注")
                        .font(F(14.5, .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(T.red))
                }
                .buttonStyle(PressableStyle())

                Button {
                    onClose()
                } label: {
                    Text("知道了")
                        .font(F(14))
                        .foregroundColor(T.sub)
                        .padding(.vertical, 4)
                }
            }
            .padding(24)
        }
    }

    private func levelName(_ l: Int) -> String {
        switch l {
        case 1: return "一等奖"
        case 2: return "二等奖"
        case 3: return "三等奖"
        case 4: return "四等奖"
        case 5: return "五等奖"
        case 6: return "六等奖"
        default: return ""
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
