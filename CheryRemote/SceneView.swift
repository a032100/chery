import SwiftUI
import UIKit

// MARK: - 场景页
struct ScenePageView: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    @State private var showToast = false
    @State private var showTrip = false
    @State private var showLocation = false
    @State private var showNewScene = false
    @State private var newSceneName = ""
    @State private var selectedCmds: Set<VehicleCommand> = []
    @AppStorage("customScenes") private var customScenesData: String = ""

    private struct CustomScene: Codable, Identifiable {
        let id: String
        let name: String
        let commands: [String]
    }

    private var customScenes: [CustomScene] {
        get {
            guard let d = customScenesData.data(using: .utf8),
                  let arr = try? JSONDecoder().decode([CustomScene].self, from: d) else { return [] }
            return arr
        }
        nonmutating set {
            if let d = try? JSONEncoder().encode(newValue),
               let s = String(data: d, encoding: .utf8) { customScenesData = s }
        }
    }

    var body: some View {
        ZStack {
            p.sceneBg.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("场景").font(.system(size: 22, weight: .heavy))
                            Text("🚗 瑞虎 9").font(.system(size: 10)).foregroundColor(Color(hex: "a08a6e"))
                        }
                        Spacer()
                        Button { newSceneName = ""; selectedCmds = []; showNewScene = true } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                Text("新建")
                            }
                            .font(.system(size: 11, weight: .semibold)).foregroundColor(.white)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(LinearGradient(colors: [Color(hex: "5b9bff"), Color(hex: "3f7bf0")], startPoint: .leading, endPoint: .trailing))
                            .cornerRadius(16)
                        }.buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 12)

                    VStack(spacing: 11) {
                        sceneCard(icon: "flame.fill", bg: Color(hex: "fff1e0"), fg: Color(hex: "ef8b2c"),
                                  title: "冬季暖车", sub: "启动发动机 → 空调 → 座椅加热 → 前挡除霜",
                                  cmds: [.start, .airOn, .seatHeat, .frontDefrost])
                        sceneCard(icon: "snowflake", bg: Color(hex: "e4f6fb"), fg: Color(hex: "1aa7b5"),
                                  title: "夏季降温", sub: "车窗通风 → 空调 → 座椅通风 → 一键降温",
                                  cmds: [.windowOpen, .airOn, .seatVent, .rapidCold])
                        sceneCard(icon: "lock.fill", bg: Color(hex: "e4f8ed"), fg: Color(hex: "1fa85c"),
                                  title: "离车上锁", sub: "关车窗 → 关天窗 → 锁车",
                                  cmds: [.windowClose, .sunroofClose, .lock])

                        // 自定义场景
                        ForEach(customScenes) { scene in
                            sceneCard(icon: "star.fill", bg: Color(hex: "f0eaff"), fg: Color(hex: "8a63d2"),
                                      title: scene.name,
                                      sub: scene.commands.joined(separator: " → "),
                                      cmds: scene.commands.compactMap { VehicleCommand(rawValue: $0) })
                        }

                        // 天气建议（实时）
                        HStack(spacing: 11) {
                            Image(systemName: VehicleStore.weatherIcon(store.weatherCode))
                                .font(.system(size: 18)).foregroundColor(Color(hex: "3f7bf0"))
                                .frame(width: 40, height: 40).background(Color(hex: "d7e6ff")).cornerRadius(12)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("天气建议 \(store.weatherTemp.map { String($0) + "°C" } ?? "--°C") · \(store.weatherDesc)")
                                    .font(.system(size: 9, weight: .semibold)).foregroundColor(Color(hex: "3f7bf0"))
                                    .padding(.horizontal, 6).padding(.vertical, 2).background(Color(hex: "d7e6ff")).cornerRadius(8)
                                Text((store.weatherTemp ?? 20) <= 10 ? "气温偏低，提前暖车除霜" : "\(store.weatherCity)实时天气")
                                    .font(.system(size: 12, weight: .bold))
                                Text("一键执行：远程启动 → 开启空调 → 前挡除霜")
                                    .font(.system(size: 9)).foregroundColor(p.textSecondary).lineLimit(2)
                            }
                            Spacer(minLength: 0)
                            Button { runScene([.start, .airOn, .frontDefrost]) } label: {
                                Text("提前暖车").font(.system(size: 10, weight: .semibold)).foregroundColor(.white)
                                    .padding(.horizontal, 11).padding(.vertical, 8).background(Color(hex: "3f7bf0")).cornerRadius(14)
                            }.buttonStyle(.plain)
                        }
                        .padding(14)
                        .background(LinearGradient(colors: scheme == .dark ? [Color(hex: "1c3050"), Color(hex: "21385c")] : [Color(hex: "e8f1ff"), Color(hex: "f0f5ff")], startPoint: .leading, endPoint: .trailing))
                        .cornerRadius(16)

                        Button { Task { await store.loadTripRecords(); showTrip = true } } label: {
                            listRow(icon: "book.fill", bg: Color(hex: "fff1de"), fg: Color(hex: "e08b2c"), title: "行程记录")
                        }.buttonStyle(.plain)
                        Button { Task { await store.refreshLocation(); showLocation = true } } label: {
                            listRow(icon: "mappin", bg: Color(hex: "e8f0ff"), fg: Color(hex: "3f7bf0"), title: "记录当前停车位置")
                        }.buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 100)
            }
        }
        .overlay(alignment: .bottom) {
            if showToast {
                Text(store.status).font(.system(size: 12, weight: .medium)).foregroundColor(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10).background(Color.black.opacity(0.78))
                    .cornerRadius(12).padding(.bottom, 96).transition(.opacity)
            }
        }
        .sheet(isPresented: $showTrip) {
            TripSheet()
        }
        .sheet(isPresented: $showLocation) {
            SceneDataSheet(title: "停车位置 / 车辆定位", content: store.locationText)
        }
        .sheet(isPresented: $showNewScene) {
            newSceneSheet
        }
    }

    /// 新建自定义场景弹层
    private var newSceneSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 14) {
                TextField("场景名称（如：回家模式）", text: $newSceneName)
                    .textFieldStyle(.roundedBorder)
                Text("选择要依次执行的指令：").font(.system(size: 12, weight: .bold)).foregroundColor(p.textSecondary)
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(VehicleCommand.allCases) { cmd in
                            Button {
                                if selectedCmds.contains(cmd) { selectedCmds.remove(cmd) } else { selectedCmds.insert(cmd) }
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: ControlGrid.icon(for: cmd)).font(.system(size: 16))
                                    Text(cmd.rawValue).font(.system(size: 10))
                                }
                                .frame(maxWidth: .infinity).padding(.vertical, 10)
                                .foregroundColor(selectedCmds.contains(cmd) ? .white : p.text)
                                .background(selectedCmds.contains(cmd) ? Color(hex: "3f7bf0") : (scheme == .dark ? Color(hex: "1c2b40") : Color(hex: "eef2f8")))
                                .cornerRadius(10)
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding()
            .navigationTitle("新建场景")
            .navigationBarItems(
                leading: Button("取消") { showNewScene = false },
                trailing: Button("保存") { saveCustomScene() }
            )
        }
        .navigationViewStyle(.stack)
    }

    private func saveCustomScene() {
        let name = newSceneName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !selectedCmds.isEmpty else { return }
        let scene = CustomScene(id: UUID().uuidString, name: name,
                                commands: selectedCmds.map { $0.rawValue })
        var list = customScenes
        list.append(scene)
        customScenes = list
        showNewScene = false
    }

    private func sceneCard(icon: String, bg: Color, fg: Color, title: String, sub: String, cmds: [VehicleCommand]) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon).font(.system(size: 19, weight: .semibold))
                .foregroundColor(fg).frame(width: 40, height: 40).background(bg).cornerRadius(12)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .bold))
                Text(sub).font(.system(size: 9)).foregroundColor(p.textSecondary).lineSpacing(2)
            }
            Spacer(minLength: 0)
            Button { runScene(cmds) } label: {
                HStack(spacing: 3) {
                    Image(systemName: "play.fill").font(.system(size: 10))
                    Text("执行")
                }
                .font(.system(size: 10, weight: .bold)).foregroundColor(Color(hex: "3f7bf0"))
                .padding(.horizontal, 11).padding(.vertical, 7).background(Color(hex: "eaf1ff")).cornerRadius(14)
            }.buttonStyle(.plain)
        }
        .padding(14).background(scheme == .dark ? Color(hex: "241d16") : .white).cornerRadius(16)
        .shadow(color: Color.black.opacity(scheme == .dark ? 0.2 : 0.05), radius: 8, x: 0, y: 4)
    }

    private func listRow(icon: String, bg: Color, fg: Color, title: String) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                .foregroundColor(fg).frame(width: 34, height: 34).background(bg).cornerRadius(10)
            Text(title).font(.system(size: 12, weight: .semibold))
            Spacer()
            Image(systemName: "chevron.right").foregroundColor(Color(hex: "c3bcb2"))
        }
        .padding(14).background(scheme == .dark ? Color(hex: "241d16") : .white).cornerRadius(14)
        .shadow(color: Color.black.opacity(scheme == .dark ? 0.2 : 0.04), radius: 6, x: 0, y: 3)
    }

    private func runScene(_ cmds: [VehicleCommand]) {
        Task {
            for cmd in cmds { await store.perform(cmd) }
            showToast = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { showToast = false }
        }
    }
}

// MARK: - 我的页（含主题切换）
struct MineView: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    @AppStorage("themePreference") private var theme: ThemePreference = .system
    @State private var showLogoutConfirm = false
    @State private var pwdInput: String = ""
    @State private var showRawState = false
    @State private var copiedState = false
    @State private var showVehicleSwitch = false

    var body: some View {
        ZStack {
            p.homeBg.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // 用户信息
                    HStack(spacing: 14) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 54)).foregroundColor(p.accent)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("车控助手").font(.system(size: 18, weight: .heavy))
                            Text(maskPhone(store.phone)).font(.system(size: 12)).foregroundColor(p.textSecondary)
                        }
                        Spacer()
                    }
                    .padding(16).background(p.card).cornerRadius(16)
                    .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)

                    // 外观设置
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            Image(systemName: "paintbrush.fill").foregroundColor(p.accent)
                            Text("外观主题").font(.system(size: 14, weight: .bold))
                        }
                        HStack(spacing: 0) {
                            ForEach(ThemePreference.allCases) { t in
                                Button {
                                    withAnimation { theme = t }
                                } label: {
                                    VStack(spacing: 5) {
                                        Image(systemName: icon(for: t))
                                            .font(.system(size: 20))
                                        Text(t.rawValue).font(.system(size: 11, weight: .semibold))
                                    }
                                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                                    .foregroundColor(theme == t ? .white : p.textSecondary)
                                    .background(theme == t ? p.accent : Color.clear)
                                    .cornerRadius(12)
                                }.buttonStyle(.plain)
                            }
                        }
                        .padding(4)
                        .background(scheme == .dark ? Color(hex: "182334") : Color(hex: "eef1f6"))
                        .cornerRadius(14)
                        Text("选择「跟随系统」将自动适配系统的深色模式。")
                            .font(.system(size: 10)).foregroundColor(p.textSecondary)
                    }
                    .padding(16).background(p.card).cornerRadius(16)
                    .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)

                    // 车控密码
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "key.fill").foregroundColor(p.accent)
                            Text("车控密码").font(.system(size: 14, weight: .bold))
                        }
                        Text("奇瑞指令被服务器拒绝(400)时，多半是需要你在官方 App 里设置的「控制密码」。填写后保存再试。")
                            .font(.system(size: 10)).foregroundColor(p.textSecondary)
                        HStack {
                            SecureField("输入车控密码", text: $pwdInput)
                                .textFieldStyle(.roundedBorder)
                            Button {
                                Task { await store.setControlPassword(pwdInput); pwdInput = "" }
                            } label: {
                                Text("保存").font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
                                    .padding(.horizontal, 14).padding(.vertical, 9)
                                    .background(p.accent).cornerRadius(9)
                            }.buttonStyle(.plain)
                        }
                        if !store.controlPassword.isEmpty {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(p.green)
                                Text("已设置密码，指令将自动携带").font(.system(size: 10)).foregroundColor(p.green)
                            }
                        }
                    }
                    .padding(16).background(p.card).cornerRadius(16)
                    .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)

                    // 车辆信息 / 功能
                    VStack(spacing: 0) {
                        mineRow(icon: "info.circle.fill", tone: "blue", title: "当前车辆", value: store.vehicleRows.first?.label ?? "未选择")
                        Divider().background(p.divider)
                        mineRow(icon: "cross.case.fill", tone: "red", title: "车辆检测", value: "")
                        Divider().background(p.divider)
                        mineRow(icon: "key.fill", tone: "orange", title: "读取功能权限", value: "")
                        Divider().background(p.divider)
                        mineRow(icon: "doc.text.fill", tone: "purple", title: "车况原始数据", value: "")
                        Divider().background(p.divider)
                        mineRow(icon: "arrow.triangle.2.circlepath", tone: "cyan", title: "刷新车辆与车况", value: "")
                    }
                    .background(p.card).cornerRadius(16)
                    .actionSheet(isPresented: $showVehicleSwitch) {
                        ActionSheet(title: Text("切换车辆"), buttons: vehicleSwitchButtons)
                    }
                    .sheet(isPresented: $showRawState) {
                        NavigationView {
                            VStack(alignment: .leading, spacing: 8) {
                                if store.stateError.isEmpty {
                                    Text(store.stateText)
                                        .font(.system(size: 11, design: .monospaced))
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                } else {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("读取失败：").font(.headline).foregroundColor(.orange)
                                        Text(store.stateError).font(.system(size: 12)).foregroundColor(.orange)
                                        Text(store.status).font(.system(size: 11)).foregroundColor(p.textSecondary)
                                    }.frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding()
                            .navigationTitle("车况原始数据")
                            .navigationBarItems(trailing: Button {
                                UIPasteboard.general.string = store.stateText + "\n" + store.status
                                copiedState = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedState = false }
                            } label: {
                                Text(copiedState ? "已复制" : "复制全部")
                            })
                        }
                    }
                    .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)

                    // 关于
                    Text("本应用调用开源 chery-cloud-sdk，为非官方协议，功能未经实车验证。请仅在你自己的车辆上使用，注意账号安全。")
                        .font(.system(size: 10)).foregroundColor(p.textSecondary)
                        .padding(.horizontal, 6)

                    Button {
                        showLogoutConfirm = true
                    } label: {
                        Text("退出登录").font(.system(size: 14, weight: .semibold)).foregroundColor(.red)
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(p.card).cornerRadius(14)
                    }
                    .alert("确认退出", isPresented: $showLogoutConfirm) {
                        Button("取消", role: .cancel) { }
                        Button("退出", role: .destructive) { store.logout() }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 100)
            }
        }
    }

    private var vehicleSwitchButtons: [ActionSheet.Button] {
        var buttons: [ActionSheet.Button] = []
        for row in store.vehicleRows {
            let vin = row.vin
            let label = row.label
            let selected = vin == store.selectedVIN
            buttons.append(.default(Text("\(selected ? "✓ " : "")\(label)"), action: {
                store.selectedVIN = vin
                Task { await store.loadState() }
            }))
        }
        if buttons.isEmpty { buttons.append(.default(Text("暂无车辆，请先刷新"), action: {})) }
        buttons.append(.cancel())
        return buttons
    }

    private func icon(for t: ThemePreference) -> String {
        switch t { case .system: return "gearshape.2.fill"; case .light: return "sun.max.fill"; case .dark: return "moon.fill" }
    }
    private func maskPhone(_ s: String) -> String {
        guard s.count == 11 else { return s }
        return String(s.prefix(3)) + "****" + String(s.suffix(4))
    }
    private func mineRow(icon: String, tone: String, title: String, value: String) -> some View {
        HStack(spacing: 11) {
            let t = p.tone(tone)
            Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                .foregroundColor(t.1).frame(width: 34, height: 34).background(t.0).cornerRadius(10)
            Text(title).font(.system(size: 13, weight: .semibold))
            Spacer()
            if !value.isEmpty { Text(value).font(.system(size: 11)).foregroundColor(p.textSecondary).lineLimit(1) }
            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundColor(p.textSecondary)
        }
        .padding(14).contentShape(Rectangle())
        .onTapGesture {
            if title == "刷新车辆与车况" { Task { await store.loadVehicles(); await store.loadState() } }
            else if title == "车况原始数据" { showRawState = true }
            else if title == "当前车辆" { showVehicleSwitch = true }
            else if title == "车辆检测" { Task { await store.perform(.vehicleInspection) } }
            else if title == "读取功能权限" { Task { await store.loadPermissions() } }
        }
    }
}

// MARK: - 场景数据展示弹层（行程 / 定位）
struct SceneDataSheet: View {
    let title: String
    let content: String
    @Environment(\.colorScheme) private var scheme
    @State private var copied = false

    var body: some View {
        NavigationView {
            ScrollView {
                Text(content.isEmpty ? "暂无数据" : content)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .navigationTitle(title)
            .navigationBarItems(trailing: Button {
                UIPasteboard.general.string = content
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
            } label: {
                Text(copied ? "已复制" : "复制")
            })
        }
        .navigationViewStyle(.stack)
    }
}
