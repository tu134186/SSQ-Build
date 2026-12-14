import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.presentationMode) private var presentationMode

    @AppStorage("dark_mode") private var darkMode = false
    @AppStorage("font_scale") private var fontScale = 1.0
    @AppStorage("notify_draw") private var notifyDraw = false
    @AppStorage("notify_win") private var notifyWin = false
    @AppStorage("notify_holiday") private var notifyHoliday = false
    @AppStorage("ai_model") private var aiModel = "deepseek-chat"
    @AppStorage("app_lock") private var appLock = false
    @State private var showStatement = false
    @State private var showShops = false

    @State private var aiKey: String = AppPref.aiKey
    @State private var showKey = false
    @State private var showImport = false
    @State private var localTip: String?
    @State private var importText = ""

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text("设置")
                        .font(F(17, .bold))
                        .foregroundColor(T.ink)
                    Spacer()
                    Button {
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(F(24))
                            .foregroundColor(T.faint)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 6)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        reminderCard
                        appearanceCard
                        securityCard
                        ticketCard
                        shopsCard
                        aiCard
                        aboutCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
        }
        .overlay(alignment: .top) {
            if let tip = localTip {
                Text(tip)
                    .font(F(12.5, .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(Color.black.opacity(0.85)))
                    .padding(.top, 54)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onChange(of: localTip) { value in
            guard let v = value else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                if localTip == v {
                    withAnimation { localTip = nil }
                }
            }
        }
        .sheet(isPresented: $showImport) { importSheet }
        .onAppear {
        }
        .sheet(isPresented: $showShops) {
            ShopsView()
        }
        .sheet(isPresented: $showStatement) {
            StatementView()
                .environmentObject(store)
                .adaptiveSheetHeight()
        }
    }

    // MARK: - 提醒

    private var reminderCard: some View {
        VStack(spacing: 0) {
            cardTitle("提醒", icon: "bell.fill")

            rowToggle("开奖提醒", subtitle: "每周二、四、日 21:20 提醒你去看号码", isOn: Binding(
                get: { notifyDraw },
                set: { on in
                    notifyDraw = on
                    if on {
                        Notifier.shared.requestPermission { ok in
                            if ok {
                                Notifier.shared.syncDrawReminders(enabled: true)
                            } else {
                                notifyDraw = false
                                store.toast = "没有通知权限，去系统设置里打开"
                            }
                        }
                    } else {
                        Notifier.shared.syncDrawReminders(enabled: false)
                    }
                }
            ))

            divider

            rowToggle("中奖提醒", subtitle: "记的号码中奖了才提醒，平时不打扰", isOn: Binding(
                get: { notifyWin },
                set: { on in
                    notifyWin = on
                    if on {
                        Notifier.shared.requestPermission { ok in
                            if !ok {
                                notifyWin = false
                                store.toast = "没有通知权限，去系统设置里打开"
                            }
                        }
                    }
                }
            ))
        }
        .cardStyle()
    }

    // MARK: - 外观

    private var appearanceCard: some View {
        VStack(spacing: 0) {
            cardTitle("外观", icon: "paintbrush.fill")

            rowToggle("深色模式", subtitle: "晚上看不刺眼", isOn: $darkMode)

            divider

            VStack(alignment: .leading, spacing: 10) {
                Text("字号")
                    .font(F(14, .semibold))
                    .foregroundColor(T.ink)
                HStack(spacing: 8) {
                    fontChip("小", 0.9)
                    fontChip("标准", 1.0)
                    fontChip("大", 1.12)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .cardStyle()
    }

    private func fontChip(_ title: String, _ value: Double) -> some View {
        Button {
            fontScale = value
        } label: {
            Text(title)
                .font(F(13, .semibold))
                .foregroundColor(abs(fontScale - value) < 0.01 ? .white : T.sub)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(abs(fontScale - value) < 0.01 ? T.red : T.bg)
                )
        }
        .buttonStyle(PressableStyle())
    }

    private var shopsCard: some View {
        VStack(spacing: 0) {
            cardTitle("附近", icon: "mappin.and.ellipse")
            actionButton("找附近福利彩票店", icon: "location.fill") {
                showShops = true
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
        .cardStyle()
    }

    // MARK: - 安全

    private var securityCard: some View {
        VStack(spacing: 0) {
            cardTitle("安全", icon: "lock.fill")
            rowToggle("应用锁", subtitle: "打开 App 需要面容 ID，别人看不到你的号码", isOn: Binding(
                get: { appLock },
                set: { on in
                    appLock = on
                    if on {
                        AppLock.shared.locked = false
                        AppLock.shared.unlock()
                    }
                }
            ))
        }
        .cardStyle()
    }

    // MARK: - 号码

    private var ticketCard: some View {
        VStack(spacing: 0) {
            cardTitle("我的号码", icon: "ticket.fill")

            HStack(spacing: 10) {
                actionButton("复制号码", icon: "doc.on.doc") {
                    UIPasteboard.general.string = store.exportText
                    withAnimation {
                        localTip = store.tickets.isEmpty ? "还没有号码" : "已复制，可粘贴发给朋友"
                    }
                }
                actionButton("粘贴导入", icon: "square.and.arrow.down") {
                    importText = ""
                    showImport = true
                }
            }
            .padding(.horizontal, 16)

            actionButton("年度账单 / 中奖记录", icon: "doc.text.magnifyingglass") {
                showStatement = true
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 14)
        }
        .cardStyle()
    }

    private func actionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(F(12, .semibold))
                Text(title).font(F(13, .semibold))
            }
            .foregroundColor(T.red)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(T.softRed))
        }
        .buttonStyle(PressableStyle())
    }

    private var importSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 12) {
                Text("把导出的号码文本粘进来，每行一注，例如：\n01,02,03,04,05,06|08|x2")
                    .font(F(12))
                    .foregroundColor(T.sub)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                TextEditor(text: $importText)
                    .font(F(13, design: .monospaced))
                    .padding(10)
                    .background(T.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.line, lineWidth: 1))
                    .padding(.horizontal, 16)

                Button {
                    let n = store.importText(importText)
                    showImport = false
                    withAnimation {
                        localTip = n > 0 ? "已导入 \(n) 注" : "没有新的号码"
                    }
                } label: {
                    Text("导入")
                        .font(F(15, .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(T.red))
                }
                .buttonStyle(PressableStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .background(T.bg.ignoresSafeArea())
            .navigationTitle("导入号码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showImport = false }
                        .foregroundColor(T.sub)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("粘贴") {
                        if let s = UIPasteboard.general.string { importText = s }
                    }
                    .foregroundColor(T.red)
                }
            }
        }
    }

    // MARK: - AI

    private var aiCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            cardTitle("DeepSeek AI 选号", icon: "sparkles")

            Text("填你自己的 DeepSeek API Key，App 会按最近 50 期的热度、遗漏、奇偶比例问 AI 要一注参考号码。\nKey 只存在你手机的钥匙串里，不会写进安装包，也不会传给任何人。")
                .font(F(11.5))
                .foregroundColor(T.sub)
                .lineSpacing(3)
                .padding(.horizontal, 16)

            HStack(spacing: 8) {
                Group {
                    if showKey {
                        TextField("sk-...", text: $aiKey)
                    } else {
                        SecureField("sk-...", text: $aiKey)
                    }
                }
                .font(F(13, design: .monospaced))
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(11)
                .background(T.bg)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Button {
                    showKey.toggle()
                } label: {
                    Image(systemName: showKey ? "eye.slash" : "eye")
                        .font(F(13))
                        .foregroundColor(T.sub)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(T.bg))
                }
            }
            .padding(.horizontal, 16)

            HStack(spacing: 8) {
                modelChip("deepseek-chat", "速度快")
                modelChip("deepseek-reasoner", "会推理")
                Spacer()
            }
            .padding(.horizontal, 16)

            Button {
                AppPref.aiKey = aiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                AppPref.aiModel = aiModel
                store.aiKeySet = AppPref.hasAIKey
                withAnimation {
                    localTip = AppPref.hasAIKey ? "Key 已保存" : "Key 已清空"
                }
            } label: {
                Text("保存 Key")
                    .font(F(14, .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(aiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? T.faint : T.red)
                    )
            }
            .buttonStyle(PressableStyle())
            .padding(.horizontal, 16)

            Link(destination: URL(string: "https://platform.deepseek.com/api_keys")!) {
                HStack(spacing: 4) {
                    Text("去 DeepSeek 开放平台申请 Key")
                    Image(systemName: "arrow.up.right")
                        .font(F(10, .bold))
                }
                .font(F(11.5, .semibold))
                .foregroundColor(T.blue)
                .padding(.horizontal, 16)
            }

            Text("提醒：彩票是独立随机事件，AI 号码只是参考玩法，不能预测结果。")
                .font(F(10.5))
                .foregroundColor(T.faint)
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
        }
        .cardStyle()
    }

    private func modelChip(_ id: String, _ hint: String) -> some View {
        let selected = aiModel == id
        return Button {
            aiModel = id
        } label: {
            VStack(spacing: 1) {
                Text(id == "deepseek-chat" ? "对话版" : "推理版")
                    .font(F(12.5, .semibold))
                Text(hint)
                    .font(F(9.5))
                    .foregroundColor(selected ? Color.white.opacity(0.8) : T.faint)
            }
            .foregroundColor(selected ? .white : T.sub)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? T.red : T.bg)
            )
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: - 关于

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            cardTitle("关于", icon: "info.circle.fill")
            Text(versionText)
                .font(F(12.5, .semibold))
                .foregroundColor(T.ink)
                .padding(.horizontal, 16)
            Text("开奖数据来自中国福利彩票发行管理中心。\n本 App 不是官方应用，只做查询和记录，中奖金额以彩票中心为准。")
                .font(F(11))
                .foregroundColor(T.sub)
                .lineSpacing(3)
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
        }
        .cardStyle()
    }

    private var maskedKey: String {
        let k = AppPref.aiKey
        if k.count <= 8 { return "已填写" }
        return String(k.prefix(3)) + "****" + String(k.suffix(4))
    }

    private var versionText: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "双色球 \(v)（build \(b)）"
    }

    // MARK: - 小部件

    private func cardTitle(_ text: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(F(12, .semibold))
                .foregroundColor(T.red)
            Text(text)
                .font(F(14, .bold))
                .foregroundColor(T.ink)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    private var divider: some View {
        Rectangle()
            .fill(T.line)
            .frame(height: 1)
            .padding(.horizontal, 16)
    }

    private func rowToggle(_ title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(F(14, .semibold))
                    .foregroundColor(T.ink)
                Text(subtitle)
                    .font(F(11))
                    .foregroundColor(T.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(T.red)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
