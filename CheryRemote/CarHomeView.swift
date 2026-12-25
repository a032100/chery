import SwiftUI
import UIKit

// MARK: - 整车首页（Apple SwiftUI 原生规范）
struct CarHomeView: View {
    @EnvironmentObject var store: VehicleStore
    @AppStorage("car3dPreset") private var presetRaw: String = CarModelPreset.t9w.rawValue
    @State private var showStatus = false
    @State private var showVehicleMenu = false
    @State private var showToast = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // 系统 Large Title 下的副标题行
                HStack(spacing: 6) {
                    Circle().fill(store.hasState ? Color.green : Color.orange).frame(width: 7, height: 7)
                    Text("\(store.vehicleRows.first?.label.components(separatedBy: " · ").first ?? "瑞虎 9") · \(store.hasState ? "车况已连接" : "正在读取车况…")")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button { showVehicleMenu = true } label: {
                        Image(systemName: "gearshape").font(.system(size: 16)).foregroundStyle(.primary)
                    }.buttonStyle(.plain)
                    Button { Task { await store.loadState(); flashToast() } } label: {
                        Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 16)).foregroundStyle(.primary)
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 10)
                .actionSheet(isPresented: $showVehicleMenu) {
                    ActionSheet(title: Text("车辆与设置"),
                                message: Text("当前：\(store.vehicleRows.first?.label ?? "未选择")\n共 \(store.vehicleRows.count) 辆车"),
                                buttons: vehicleMenuButtons)
                }

                VStack(alignment: .leading, spacing: 0) {
                    // 3D 可旋转车模 + 车型/车漆 + 油量/续航/里程
                    Car3DHeroCard()

                    sectionHeader("车辆实时状态")
                    CoreStatusGrid()

                    // 车况全量状态入口
                    Button { showStatus = true } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "list.bullet.clipboard").font(.system(size: 13)).foregroundColor(.blue)
                            Text("车况 · 全量状态").font(.system(size: 13, weight: .semibold)).foregroundStyle(.primary)
                            Spacer()
                            Text(store.hasState ? "实时" : "未读取").font(.system(size: 11)).foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(.plain).padding(.top, 8)

                    sectionHeader("远程控制")
                    QuickControlGrid()

                    sectionHeader("车辆实时位置")
                    LocationCard()

                    sectionHeader("指令回执")
                    ReceiptBanner()
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationBarItems(trailing: Button { Task { await store.loadWeather(); await store.loadState(); flashToast() } } label: {
            Image(systemName: "arrow.clockwise").font(.system(size: 15))
        })
        .sheet(isPresented: $showStatus) {
            NavigationView {
                CarStatusPage().navigationTitle("车况")
            }.navigationViewStyle(.stack)
        }
        .overlay(alignment: .bottom) {
            if showToast {
                Text(store.status)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Color.black.opacity(0.8), in: Capsule())
                    .padding(.bottom, 16)
                    .transition(.opacity)
            }
        }
        .onAppear {
            store.loadCachedTrips()
            Task { await store.loadWeather() }
            if !store.hasState && store.stateError.isEmpty && store.loggedIn {
                Task { await store.loadState() }
            }
        }
    }

    private func sectionHeader(_ t: String) -> some View {
        Text(t).font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4).padding(.top, 13).padding(.bottom, 6)
    }

    private func flashToast() {
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { showToast = false }
    }

    private var vehicleMenuButtons: [ActionSheet.Button] {
        var buttons: [ActionSheet.Button] = []
        for row in store.vehicleRows {
            let sel = row.vin == store.selectedVIN
            let vin = row.vin
            buttons.append(.default(Text("\(sel ? "✓ " : "")切换车辆：\(row.label)"), action: {
                store.selectedVIN = vin
                Task { await store.loadState() }
            }))
        }
        buttons.append(.default(Text("刷新车辆列表"), action: { Task { await store.loadVehicles() } }))
        buttons.append(.default(Text("读取功能权限"), action: { Task { await store.loadPermissions(); flashToast() } }))
        buttons.append(.cancel())
        return buttons
    }
}

// MARK: - 车况 · 全量状态页
struct CarStatusPage: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.presentationMode) private var presentation
    @State private var showRaw = false

    private func textVal(_ keys: [String]) -> String {
        guard let s = store.stateJSON else { return "—" }
        for k in keys { let t = s[k].text; if !t.isEmpty { return t } }
        return "—"
    }
    private func tyreVal(_ keys: [String], hints: [String] = []) -> String {
        guard let s = store.stateJSON else { return "—" }
        if let v = tyreBar(s, keys: keys) { return String(format: "%.1f", v) }
        if !hints.isEmpty, let v = deepTyreBar(s, hints: hints) { return String(format: "%.1f", v) }
        return "—"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Circle().fill(store.hasState ? Color.green : Color.orange).frame(width: 7, height: 7)
                    Text("实时状态 · 点右上角刷新").font(.system(size: 13)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 8)

                VStack(alignment: .leading, spacing: 0) {
                    group("车辆实时位置") {
                        StatusRow(icon: "location.fill", tone: .blue, title: "经纬度",
                                  value: store.realLatLon.map { String(format: "%.4f, %.4f", $0.0, $0.1) } ?? "—")
                        StatusRow(icon: "clock", tone: .teal, title: "数据来源",
                                  value: store.hasState ? "车辆实时车况" : "—")
                    }

                    group("车身门窗") {
                        StatusRow(icon: "lock.fill", tone: .blue, title: "中控锁",
                                  value: store.realDoorLock ?? "—")
                        StatusRow(icon: "car.fill", tone: .blue, title: "车门状态",
                                  value: textVal(["doorState", "fourDoorState", "doorOpenState"]))
                        StatusRow(icon: "rectangle.on.rectangle", tone: .teal, title: "车窗",
                                  value: store.realWindow ?? "—")
                        StatusRow(icon: "arrow.up.circle.fill", tone: .indigo, title: "后备箱",
                                  value: textVal(["tailgateState", "liftgateState", "rearDoorState"]))
                        StatusRow(icon: "square", tone: .indigo, title: "天窗",
                                  value: textVal(["sunroofState", "skylightState"]))
                    }

                    group("动力座舱") {
                        StatusRow(icon: "flame.fill", tone: .orange, title: "发动机",
                                  value: store.realEngine ?? "—")
                        StatusRow(icon: "thermometer", tone: .red, title: "车内温度",
                                  value: store.realCabinTemp.map { "\(Int($0.rounded()))°C" } ?? "—")
                        StatusRow(icon: "snowflake", tone: .teal, title: "空调",
                                  value: textVal(["airState", "airConditionerState"]))
                        StatusRow(icon: "bolt.fill", tone: .green, title: "电瓶电压",
                                  value: textVal(["batteryVoltage", "volt"]))
                    }

                    group("四轮胎压") {
                        StatusRow(icon: "circle", tone: .green, title: "左前",
                                  value: tyreVal(["leftFrontTyrekPa", "lFrontTyre", "lfbfPsi", "leftFrontTirePressure"],
                                                 hints: ["leftfronttyre", "lfronttyre", "lfbf", "frontlefttire"]))
                        StatusRow(icon: "circle", tone: .green, title: "右前",
                                  value: tyreVal(["rightFrontTyrekPa", "rFrontTyre", "rhbfPsi", "rightFrontTirePressure"],
                                                 hints: ["rightfronttyre", "rfronttyre", "rhbf", "frontrighttire"]))
                        StatusRow(icon: "circle", tone: .green, title: "左后",
                                  value: tyreVal(["leftRearTyrekPa", "lRearTyre", "lfatPsi", "leftRearTirePressure"],
                                                 hints: ["leftreartyre", "lreartyre", "lfat", "rearlefttire"]))
                        StatusRow(icon: "circle", tone: .green, title: "右后",
                                  value: tyreVal(["rightRearTyrekPa", "rRearTyre", "rhatPsi", "rightRearTirePressure"],
                                                 hints: ["rightreartyre", "rreartyre", "rhat", "rearrighttire"]))
                    }

                    Button { showRaw = true } label: {
                        HStack {
                            Text("车况原始数据").font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 11)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(.plain).padding(.top, 12)
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationBarItems(
            leading: Button("关闭") { presentation.wrappedValue.dismiss() },
            trailing: Button { Task { await store.loadState() } } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 15))
            }
        )
        .sheet(isPresented: $showRaw) {
            NavigationView {
                ScrollView {
                    Text(store.stateError.isEmpty ? store.stateText : "读取失败：\(store.stateError)\n\(store.status)")
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
                .navigationTitle("车况原始数据")
                .navigationBarItems(trailing: Button("完成") { showRaw = false })
            }.navigationViewStyle(.stack)
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4).padding(.top, 12).padding(.bottom, 6)
            VStack(spacing: .zero) {
                content()
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}
