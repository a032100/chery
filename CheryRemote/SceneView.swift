import SwiftUI
import UIKit

// MARK: - 场景页（Apple 原生规范，仅 DTSP 可用指令）
struct ScenePageView: View {
    @EnvironmentObject var store: VehicleStore
    @State private var showToast = false
    @State private var showTrip = false
    @State private var showLocation = false
    @State private var showNewScene = false
    @State private var newSceneName = ""
    @State private var selectedCmds: Set<VehicleCommand> = []
    @AppStorage("customScenes") private var customScenesData: String = ""

    /// DTSP 真实可用指令集合（与首页一致，不含必失败项）
    static let supported: [VehicleCommand] = [
        .lock, .unlock, .windowOpen, .windowClose, .windowVent,
        .tailgate, .airOn, .airOff, .seatHeat, .seatVent,
        .findCar, .start, .stop
    ]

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
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Circle().fill(store.hasState ? Color.green : Color.orange).frame(width: 7, height: 7)
                    Text("\(store.vehicleRows.first?.label.components(separatedBy: " · ").first ?? "瑞虎 9") · 一键执行可用指令")
                        .font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
                }
                .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 8)

                VStack(alignment: .leading, spacing: 0) {
                    section("常用场景") {
                        sceneCard(icon: "flame.fill", tone: .orange, title: "冬季暖车",
                                  sub: "远程启动 → 开空调 → 座椅加热",
                                  cmds: [.start, .airOn, .seatHeat])
                        sceneCard(icon: "snowflake", tone: .teal, title: "夏季降温",
                                  sub: "车窗通风 → 开空调 → 座椅通风",
                                  cmds: [.windowVent, .airOn, .seatVent])
                        sceneCard(icon: "lock.fill", tone: .blue, title: "离车上锁",
                                  sub: "关窗 → 锁车",
                                  cmds: [.windowClose, .lock])
                        ForEach(customScenes) { scene in
                            sceneCard(icon: "star.fill", tone: .indigo, title: scene.name,
                                      sub: scene.commands.joined(separator: " → "),
                                      cmds: scene.commands.compactMap { VehicleCommand(rawValue: $0) })
                        }
                    }

                    section("天气建议 · 实时") {
                        weatherCard
                    }

                    section("更多") {
                        VStack(spacing: 0) {
                            listRow(icon: "book.fill", tone: .orange, title: "行程记录") {
                                Task { await store.loadTripRecords(); showTrip = true }
                            }
                            Divider().padding(.leading, 50)
                            listRow(icon: "mappin", tone: .blue, title: "记录当前停车位置") {
                                Task { await store.refreshLocation(); showLocation = true }
                            }
                            Divider().padding(.leading, 50)
                            listRow(icon: "plus.circle.fill", tone: .indigo, title: "新建自定义场景") {
                                newSceneName = ""; selectedCmds = []; showNewScene = true
                            }
                        }
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationBarItems(trailing: Button { Task { await store.loadWeather() } } label: {
            Image(systemName: "arrow.clockwise").font(.system(size: 15))
        })
        .overlay(alignment: .bottom) {
            if showToast {
                Text(store.status).font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white).padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Color.black.opacity(0.8), in: Capsule())
                    .padding(.bottom, 16).transition(.opacity)
            }
        }
        .sheet(isPresented: $showTrip) { TripSheet() }
        .sheet(isPresented: $showLocation) {
            SceneDataSheet(title: "停车位置 / 车辆定位", content: store.locationText)
        }
        .sheet(isPresented: $showNewScene) { newSceneSheet }
        .onAppear { Task { await store.loadWeather() } }
    }

    private var weatherCard: some View {
        let t = store.weatherTemp.map { "\($0)°C" } ?? "--°C"
        let cold = (store.weatherTemp ?? 20) <= 10
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(systemName: VehicleStore.weatherIcon(store.weatherCode))
                    .font(.system(size: 17)).foregroundColor(.blue)
                    .frame(width: 34, height: 34)
                    .background(Color.blue.opacity(0.13), in: RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(t) · \(store.weatherDesc)").font(.system(size: 12, weight: .semibold))
                    Text(cold ? "\(store.weatherCity) · 气温偏低，建议提前暖车" : "\(store.weatherCity)实时天气")
                        .font(.system(size: 9.5)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { runScene([.start, .airOn]) } label: {
                    Text("提前暖车").font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white).padding(.horizontal, 10).padding(.vertical, 7)
                        .background(Color.blue, in: Capsule())
                }.buttonStyle(.plain)
            }
            Text("一键执行：远程启动 → 开空调")
                .font(.system(size: 9.5)).foregroundStyle(.secondary)
                .padding(.top, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(Rectangle().fill(Color(.separator)).frame(height: 0.5), alignment: .top)
        }
        .padding(11)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary).padding(.horizontal, 4).padding(.top, 12).padding(.bottom, 6)
            VStack(spacing: 8) { content() }
        }
    }

    private func sceneCard(icon: String, tone: Color, title: String, sub: String, cmds: [VehicleCommand]) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold))
                .foregroundColor(tone).frame(width: 34, height: 34)
                .background(tone.opacity(0.13), in: RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12.5, weight: .semibold))
                Text(sub).font(.system(size: 9.5)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Button { runScene(cmds) } label: {
                Text("执行").font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.blue).padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Color.blue.opacity(0.12), in: Capsule())
            }.buttonStyle(.plain).disabled(store.isBusy)
        }
        .padding(10)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func listRow(icon: String, tone: Color, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: icon).font(.system(size: 14, weight: .semibold))
                    .foregroundColor(tone).frame(width: 30, height: 30)
                    .background(tone.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))
                Text(title).font(.system(size: 13.5, weight: .medium)).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 11).padding(.vertical, 10)
        }.buttonStyle(.plain)
    }

    private var newSceneSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 12) {
                TextField("场景名称（如：回家模式）", text: $newSceneName)
                    .textFieldStyle(.roundedBorder)
                Text("选择要依次执行的指令（仅 DTSP 可用项）：")
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(Self.supported) { cmd in
                            Button {
                                if selectedCmds.contains(cmd) { selectedCmds.remove(cmd) } else { selectedCmds.insert(cmd) }
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: Self.icon(for: cmd)).font(.system(size: 16))
                                    Text(cmd.rawValue).font(.system(size: 10))
                                }
                                .frame(maxWidth: .infinity).padding(.vertical, 10)
                                .foregroundColor(selectedCmds.contains(cmd) ? .white : .primary)
                                .background(selectedCmds.contains(cmd) ? Color.blue : Color(.secondarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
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
        }.navigationViewStyle(.stack)
    }

    private static func icon(for cmd: VehicleCommand) -> String {
        switch cmd {
        case .lock: return "lock.fill"
        case .unlock: return "lock.open.fill"
        case .windowOpen, .windowVent: return "wind"
        case .windowClose: return "rectangle.on.rectangle"
        case .tailgate: return "arrow.up.circle.fill"
        case .airOn, .airOff: return "snowflake"
        case .seatHeat: return "flame.fill"
        case .seatVent: return "wind"
        case .findCar: return "speaker.wave.2.fill"
        case .start, .stop: return "power.circle.fill"
        default: return "circle"
        }
    }

    private func saveCustomScene() {
        let name = newSceneName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !selectedCmds.isEmpty else { return }
        let ordered = Self.supported.filter { selectedCmds.contains($0) }
        let scene = CustomScene(id: UUID().uuidString, name: name, commands: ordered.map { $0.rawValue })
        var list = customScenes
        list.append(scene)
        customScenes = list
        showNewScene = false
    }

    private func runScene(_ cmds: [VehicleCommand]) {
        Task {
            for cmd in cmds {
                await store.perform(cmd)
                if store.status.contains("失败") || store.status.contains("不支持") { break }
            }
            showToast = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { showToast = false }
        }
    }
}

// MARK: - 我的页（Apple 分组列表规范）
struct MineView: View {
    @EnvironmentObject var store: VehicleStore
    @AppStorage("themePreference") private var theme: ThemePreference = .system
    @State private var showLogoutConfirm = false
    @State private var pwdInput: String = ""
    @State private var showRawState = false
    @State private var showVehicleSwitch = false
    @State private var copiedState = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 52)).foregroundColor(.blue)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("车控助手").font(.system(size: 18, weight: .bold))
                        Text(maskPhone(store.phone)).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))

                // 外观主题
                VStack(alignment: .leading, spacing: 10) {
                    Label("外观主题", systemImage: "paintbrush.fill").font(.system(size: 14, weight: .semibold))
                    HStack(spacing: 0) {
                        ForEach(ThemePreference.allCases) { t in
                            Button {
                                withAnimation { theme = t }
                            } label: {
                                VStack(spacing: 5) {
                                    Image(systemName: icon(for: t)).font(.system(size: 19))
                                    Text(t.rawValue).font(.system(size: 11, weight: .semibold))
                                }
                                .frame(maxWidth: .infinity).padding(.vertical, 10)
                                .foregroundColor(theme == t ? .white : .primary)
                                .background(theme == t ? Color.blue : Color(.tertiarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    Text("选择「跟随系统」将自动适配系统深色模式。")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))

                // 车控密码
                VStack(alignment: .leading, spacing: 10) {
                    Label("车控密码", systemImage: "key.fill").font(.system(size: 14, weight: .semibold))
                    Text("指令被服务器拒绝(400)时，多半需要在官方 App 里设置的「控制密码」。填写后保存再试。")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                    HStack {
                        SecureField("输入车控密码", text: $pwdInput).textFieldStyle(.roundedBorder)
                        Button {
                            Task { await store.setControlPassword(pwdInput); pwdInput = "" }
                        } label: {
                            Text("保存").font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white).padding(.horizontal, 14).padding(.vertical, 8)
                                .background(Color.blue, in: RoundedRectangle(cornerRadius: 9))
                        }.buttonStyle(.plain)
                    }
                    if !store.controlPassword.isEmpty {
                        Label("已设置密码，指令将自动携带", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 10)).foregroundColor(.green)
                    }
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))

                // 车辆与数据
                VStack(spacing: 0) {
                    mineRow(icon: "car.fill", tone: .blue, title: "当前车辆", value: store.vehicleRows.first?.label ?? "未选择") {
                        showVehicleSwitch = true
                    }
                    Divider().padding(.leading, 50)
                    mineRow(icon: "key.fill", tone: .orange, title: "读取功能权限", value: "") {
                        Task { await store.loadPermissions() }
                    }
                    Divider().padding(.leading, 50)
                    mineRow(icon: "doc.text.fill", tone: .purple, title: "车况原始数据", value: "") {
                        showRawState = true
                    }
                    Divider().padding(.leading, 50)
                    mineRow(icon: "arrow.triangle.2.circlepath", tone: .cyan, title: "刷新车辆与车况", value: "") {
                        Task { await store.loadVehicles(); await store.loadState() }
                    }
                }
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .actionSheet(isPresented: $showVehicleSwitch) {
                    ActionSheet(title: Text("切换车辆"), buttons: vehicleSwitchButtons)
                }

                HStack {
                    Text("版本")
                    Spacer()
                    Text("11.0 (11) · Apple 规范版")
                }
                .font(.system(size: 11)).foregroundStyle(.secondary).padding(.horizontal, 4)

                Text("本应用调用开源 chery-cloud-sdk，为非官方协议，功能未经实车验证。请仅在你自己的车辆上使用，注意账号安全。")
                    .font(.system(size: 10)).foregroundStyle(.secondary).padding(.horizontal, 4)

                Button { showLogoutConfirm = true } label: {
                    Text("退出登录").font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.red).frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .sheet(isPresented: $showRawState) {
            NavigationView {
                VStack(alignment: .leading, spacing: 8) {
                    if store.stateError.isEmpty {
                        Text(store.stateText).font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("读取失败：").font(.headline).foregroundColor(.orange)
                            Text(store.stateError).font(.system(size: 12)).foregroundColor(.orange)
                            Text(store.status).font(.system(size: 11)).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding()
                .navigationTitle("车况原始数据")
                .navigationBarItems(trailing: Button {
                    UIPasteboard.general.string = store.stateText + "\n" + store.status
                    copiedState = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedState = false }
                } label: { Text(copiedState ? "已复制" : "复制全部") })
            }.navigationViewStyle(.stack)
        }
        .alert("确认退出", isPresented: $showLogoutConfirm) {
            Button("取消", role: .cancel) { }
            Button("退出", role: .destructive) { store.logout() }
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
    private func mineRow(icon: String, tone: Color, title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: icon).font(.system(size: 14, weight: .semibold))
                    .foregroundColor(tone).frame(width: 30, height: 30)
                    .background(tone.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))
                Text(title).font(.system(size: 13.5, weight: .medium)).foregroundStyle(.primary)
                Spacer()
                if !value.isEmpty { Text(value).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1) }
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 11).padding(.vertical, 10)
        }.buttonStyle(.plain)
    }
}

// MARK: - 场景数据展示弹层（行程 / 定位）
struct SceneDataSheet: View {
    let title: String
    let content: String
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
            } label: { Text(copied ? "已复制" : "复制") })
        }.navigationViewStyle(.stack)
    }
}
