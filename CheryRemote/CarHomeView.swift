import SwiftUI
import UIKit

// MARK: - 整车首页
struct CarHomeView: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    @State private var subTab = 0
    @State private var showToast = false
    @State private var showVehicleMenu = false

    var body: some View {
        ZStack {
            p.homeBg.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // 顶部车名 + 状态
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(store.vehicleRows.first?.label ?? "我的爱车")
                                    .font(.system(size: 19, weight: .heavy))
                                    .lineLimit(1)
                            }
                            HStack(spacing: 5) {
                                Circle().fill(store.hasState ? Color.green : Color.orange).frame(width: 6, height: 6)
                                Text(store.hasState ? "车况已连接" : (store.stateError.isEmpty ? "正在读取车况…" : "车况读取失败，点右侧刷新"))
                                    .font(.system(size: 10)).foregroundColor(p.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                        HStack(spacing: 16) {
                            Button { showVehicleMenu = true } label: { Image(systemName: "gearshape").font(.system(size: 17)) }
                            Button { Task { await store.loadState(); flashToast() } } label: {
                                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 17))
                            }
                        }
                        .foregroundColor(p.text)
                        .actionSheet(isPresented: $showVehicleMenu) {
                            ActionSheet(
                                title: Text("车辆与设置"),
                                message: Text("当前：\(store.vehicleRows.first?.label ?? "未选择")\n共 \(store.vehicleRows.count) 辆车"),
                                buttons: vehicleMenuButtons
                            )
                        }
                    }
                    .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 10)

                    VStack(spacing: 0) {
                        HeroCarCard(height: 172)
                        DataBar()
                        TipBar(compact: p.isDark)
                            .padding(.top, 10)

                        // 控车 / 能源 / 状态
                        HStack(spacing: 0) {
                            subTabButton(0, icon: "rectangle.grid.2x2.fill", title: "控车")
                            subTabButton(1, icon: "bolt.fill", title: "能源")
                            subTabButton(2, icon: "chart.bar.fill", title: "状态")
                        }
                        .padding(3)
                        .background(scheme == .dark ? Color(hex: "182334") : Color(hex: "eef1f6"))
                        .cornerRadius(13)
                        .padding(.top, 11)

                        switch subTab {
                        case 1: EnergyPage().padding(.top, 12)
                        case 2: StatusPage().padding(.top, 12)
                        default:
                            ControlGrid(onCommand: runCmd, flash: flashToast).padding(.top, 12)
                            ReceiptBanner().padding(.top, 12)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 100)
            }
        }
        .onAppear {
            store.loadCachedTrips()
            Task { await store.loadWeather() }
            if !store.hasState && store.stateError.isEmpty && store.loggedIn {
                Task { await store.loadState() }
            }
        }
        .overlay(alignment: .bottom) {
            if showToast {
                Text(store.status)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Color.black.opacity(0.78))
                    .cornerRadius(12)
                    .padding(.bottom, 96)
                    .transition(.opacity)
            }
        }
    }

    private func subTabButton(_ idx: Int, icon: String, title: String) -> some View {
        Button {
            withAnimation { subTab = idx }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 13))
                Text(title).font(.system(size: 12, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(subTab == idx ? (scheme == .dark ? Color(hex: "26364e") : .white) : Color.clear)
            .foregroundColor(subTab == idx ? p.accent : p.textSecondary)
            .cornerRadius(10)
            .shadow(color: subTab == idx ? Color.black.opacity(0.08) : .clear, radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func flashToast() {
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { showToast = false }
    }

    private func runCmd(_ cmd: VehicleCommand) {
        Task { await store.perform(cmd); flashToast() }
    }

    private var vehicleMenuButtons: [ActionSheet.Button] {
        var buttons: [ActionSheet.Button] = []
        // 车辆切换
        for row in store.vehicleRows {
            let isSelected = row.vin == store.selectedVIN
            let vin = row.vin
            let label = row.label
            buttons.append(.default(Text("\(isSelected ? "✓ " : "")切换车辆：\(label)"), action: {
                store.selectedVIN = vin
                Task { await store.loadState() }
            }))
        }
        buttons.append(.default(Text("刷新车辆列表"), action: { Task { await store.loadVehicles() } }))
        buttons.append(.default(Text("读取功能权限"), action: { Task { await store.loadPermissions(); flashToast() } }))
        buttons.append(.default(Text("车辆检测"), action: { runCmd(.vehicleInspection) }))
        buttons.append(.cancel())
        return buttons
    }
}

// MARK: - 控车功能网格（按分组覆盖全部可用指令）
struct ControlGrid: View {
    let onCommand: (VehicleCommand) -> Void
    let flash: () -> Void

    // 指令 → 图标 / 色调
    static func icon(for cmd: VehicleCommand) -> String {
        switch cmd {
        case .lock: return "lock.fill"
        case .unlock: return "lock.open.fill"
        case .windowOpen, .windowVent: return "wind"
        case .windowClose: return "rectangle.on.rectangle"
        case .sunroofOpen, .sunroofClose: return "rectangle.portrait.and.arrow.right"
        case .tailgate, .tailgateClose: return "arrow.up.circle.fill"
        case .frunk: return "cube"
        case .airOn: return "snowflake"
        case .airOff: return "power.circle.fill"
        case .seatHeat: return "flame"
        case .seatVent: return "wind"
        case .frontDefrost, .rearDefrost: return "thermometer.sun"
        case .rapidHeat: return "flame.fill"
        case .rapidCold: return "snowflake"
        case .start: return "power.circle.fill"
        case .stop: return "power"
        case .reserve: return "clock.fill"
        case .chargeStart, .chargeStop: return "bolt.fill"
        case .batteryHeat: return "battery.100.bolt"
        case .findCar: return "speaker.wave.2.fill"
        case .eagleEye: return "eye.fill"
        case .welcomeLight: return "lightbulb.fill"
        case .lowBeam: return "lightbulb.fill"
        case .steeringHeat: return "circle.fill"
        case .sunShade: return "rectangle.inset.fill"
        case .sentinel: return "eye.circle.fill"
        case .petMode: return "heart.fill"
        case .theftRemind: return "bell.badge.fill"
        case .vehicleInspection: return "cross.case.fill"
        case .locate: return "location.fill"
        case .wakeup: return "bolt.fill"
        }
    }
    static func tone(for cmd: VehicleCommand) -> String {
        switch cmd.group {
        case .door: return "blue"
        case .climate: return "cyan"
        case .energy: return "green"
        case .comfort: return "orange"
        case .safety: return "purple"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(CommandGroup.allCases) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text(group.rawValue)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(p.textSecondary)
                        .padding(.leading, 2)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                        ForEach(VehicleCommand.allCases.filter { $0.group == group }) { cmd in
                            FunctionCell(icon: Self.icon(for: cmd), tone: Self.tone(for: cmd), name: cmd.rawValue, sub: "", on: false) {
                                onCommand(cmd)
                                flash()
                            }
                        }
                    }
                }
            }
        }
    }

    private var p: Palette { Palette(scheme: scheme) }
    @Environment(\.colorScheme) private var scheme
}

// MARK: - 能源页
struct EnergyPage: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    private func fmt(_ v: Double?) -> String { guard let v = v else { return "—" }; return "\(Int(v.rounded()))" }

    var body: some View {
        VStack(spacing: 0) {
            if !store.hasState && !store.stateError.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    Text("车况读取失败：\(store.stateError)").font(.system(size: 11)).foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10).background(Color.orange.opacity(0.12)).cornerRadius(10)
                .padding(.bottom, 10)
            }
            HStack(spacing: 10) {
                bigCard(title: "⛽ 剩余油量/电量", tag: store.hasState ? "实时" : "未读取", value: fmt(store.realFuel ?? store.realBattery), unit: "/100", progress: CGFloat((store.realFuel ?? store.realBattery ?? 0) / 100), barColor: .green)
                bigCard(title: "预计续航", tag: store.hasState ? "实时" : "未读取", value: fmt(store.realRange), unit: "km", progress: CGFloat(min((store.realRange ?? 0) / 700, 1)), barColor: .blue)
            }
            HStack(spacing: 0) {
                mini(k: "动力电池电量", v: store.hasState ? fmt(store.realBattery) + "%" : "—")
                sep
                mini(k: "总里程", v: store.hasState ? fmt(store.realOdometer) + " km" : "—")
                sep
                mini(k: "数据来源", v: store.hasState ? "车辆实时" : "未连接")
            }
            .background(p.card)
            .cornerRadius(14)
            .shadow(color: p.cardShadow, radius: 6, x: 0, y: 3)
            .padding(.top, 11)
        }
    }

    private func bigCard(title: String, tag: String, value: String, unit: String, progress: CGFloat, barColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title).font(.system(size: 11, weight: .bold))
                Spacer()
                Text(tag).font(.system(size: 9)).foregroundColor(p.green)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(.system(size: 32, weight: .heavy)).padding(.top, 9)
                Text(unit).font(.system(size: 12, weight: .semibold)).foregroundColor(p.textSecondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3).fill(scheme == .dark ? Color(hex: "2b3a50") : Color(hex: "eef2ef"))
                    RoundedRectangle(cornerRadius: 3).fill(barColor)
                        .frame(width: g.size.width * progress)
                }
            }
            .frame(height: 6).padding(.top, 10)
            Text(barColor == .green ? (store.hasState ? "实时油量/电量" : "尚未读取车况") : (store.hasState ? "满油/满电估算续航" : "尚未读取车况"))
                .font(.system(size: 9)).foregroundColor(p.textSecondary).padding(.top, 5)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(p.card)
        .cornerRadius(16)
        .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)
    }

    private func mini(k: String, v: String) -> some View {
        VStack(spacing: 4) {
            Text(k).font(.system(size: 9)).foregroundColor(p.textSecondary)
            Text(v).font(.system(size: 15, weight: .heavy))
        }.frame(maxWidth: .infinity).padding(.vertical, 13)
    }
    private var sep: some View { Rectangle().fill(p.divider).frame(width: 1, height: 30) }
}

// MARK: - 状态页
struct StatusPage: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    private func tyreVal(_ keys: [String], hints: [String] = []) -> String {
        guard let s = store.stateJSON else { return "—" }
        if let v = tyreBar(s, keys: keys) { return String(format: "%.1f", v) }
        if !hints.isEmpty, let v = deepTyreBar(s, hints: hints) { return String(format: "%.1f", v) }
        return "—"
    }
    private func textVal(_ keys: [String]) -> String {
        guard let s = store.stateJSON else { return "—" }
        for k in keys { let t = s[k].text; if !t.isEmpty { return t } }
        return "—"
    }

    var body: some View {
        VStack(spacing: 0) {
            // 爱车体检
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(scheme == .dark ? Color(hex: "224534") : Color(hex: "e6f5ec"), lineWidth: 5)
                    Circle().trim(from: 0, to: 0.78)
                        .stroke(p.green, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(store.hasState ? "OK" : "—").font(.system(size: 9, weight: .heavy)).foregroundColor(p.green)
                }.frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.hasState ? "爱车体检 · 车况已读取" : "爱车体检 · 尚未读取").font(.system(size: 12, weight: .bold))
                    Text(store.hasState ? "数据来自车辆实时车况" : "点右上角刷新以读取车况").font(.system(size: 9)).foregroundColor(p.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(p.textSecondary)
            }
            .padding(11).background(p.card).cornerRadius(14)
            .shadow(color: p.cardShadow, radius: 6, x: 0, y: 3)

            // 四轮胎压：按 SDK VehicleHealth spec 的多平台字段全量兜底
            HStack(spacing: 0) {
                tyre("左前", tyreVal(["leftFrontTyrekPa", "lFrontTyre", "lfbfPsi", "leftFrontTirePressure"], hints: ["leftfronttyre", "lfronttyre", "lfbf", "frontlefttire", "front_left_tire"]), textVal(["lFrontTyreTemp", "leftFrontTireTemperature"]) + "°")
                tyre("右前", tyreVal(["rightFrontTyrekPa", "rFrontTyre", "rhbfPsi", "rightFrontTirePressure"], hints: ["rightfronttyre", "rfronttyre", "rhbf", "frontrighttire", "front_right_tire"]), textVal(["rFrontTyreTemp", "rightFrontTireTemperature"]) + "°")
                tyre("左后", tyreVal(["leftRearTyrekPa", "lRearTyre", "lfatPsi", "leftRearTirePressure"], hints: ["leftreartyre", "lreartyre", "lfat", "rearlefttire", "rear_left_tire"]), textVal(["lRearTyreTemp", "leftBackTireTemperature"]) + "°")
                tyre("右后", tyreVal(["rightRearTyrekPa", "rRearTyre", "rhatPsi", "rightRearTirePressure"], hints: ["rightreartyre", "rreartyre", "rhat", "rearrighttire", "rear_right_tire"]), textVal(["rRearTyreTemp", "rightBackTireTemperature"]) + "°")
            }
            .background(p.card).cornerRadius(14)
            .shadow(color: p.cardShadow, radius: 6, x: 0, y: 3)
            .padding(.top, 11)

            statusRow(icon: "lock.fill", tone: "green", title: "车门与锁止", sub: store.hasState ? "见实时车况" : "尚未读取", tag: store.hasState ? "实时" : "—")
            statusRow(icon: "rectangle.on.rectangle", tone: "blue", title: "车窗与天窗", sub: store.hasState ? "见实时车况" : "尚未读取", tag: store.hasState ? "实时" : "—")
        }
    }

    @AppStorage("tyreWarnBar") private var tyreWarnBar: Double = 0

    private func tyre(_ pos: String, _ val: String, _ temp: String) -> some View {
        let num = Double(val)
        let warn = tyreWarnBar > 0 && num != nil && num! < tyreWarnBar
        return VStack(spacing: 3) {
            HStack(spacing: 3) {
                Circle().fill(warn ? Color.orange : Color.green).frame(width: 5, height: 5)
                Text(pos).font(.system(size: 9)).foregroundColor(p.textSecondary)
            }
            Text(val).font(.system(size: 17, weight: .heavy))
                .foregroundColor(warn ? .orange : p.text)
            Text(temp).font(.system(size: 8)).foregroundColor(p.textSecondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 12)
    }

    private func statusRow(icon: String, tone: String, title: String, sub: String, tag: String) -> some View {
        HStack(spacing: 10) {
            let t = p.tone(tone)
            Image(systemName: icon).font(.system(size: 16, weight: .semibold))
                .foregroundColor(t.1).frame(width: 34, height: 34).background(t.0).cornerRadius(10)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12, weight: .bold))
                Text(sub).font(.system(size: 9)).foregroundColor(p.textSecondary)
            }
            Spacer()
            Text(tag).font(.system(size: 10, weight: .semibold)).foregroundColor(p.green)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(scheme == .dark ? Color(hex: "173a2b") : Color(hex: "e9f8ef"))
                .cornerRadius(12)
        }
        .padding(12).background(p.card).cornerRadius(14)
        .shadow(color: p.cardShadow, radius: 6, x: 0, y: 3)
        .padding(.top, 11)
    }
}

// MARK: - 常驻指令回执（含完整错误，可复制）
struct ReceiptBanner: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    @State private var copied = false

    private var isFail: Bool {
        store.lastResult.contains("失败") || store.lastResult.contains("超时") || store.lastResult.contains("拒绝")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: isFail ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundColor(isFail ? .orange : p.green)
                Text("最近指令回执").font(.system(size: 12, weight: .bold))
                Spacer()
                Button {
                    UIPasteboard.general.string = store.lastResult + "\n" + store.status
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        Text(copied ? "已复制" : "复制")
                    }
                    .font(.system(size: 10, weight: .semibold)).foregroundColor(p.accent)
                }.buttonStyle(.plain)
            }
            Text(store.lastResult)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(isFail ? (scheme == .dark ? Color(hex: "f0a24a") : Color(hex: "b5451a")) : p.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Text(store.status)
                .font(.system(size: 10)).foregroundColor(p.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .padding(13)
        .background(isFail ? (scheme == .dark ? Color(hex: "3a2418") : Color(hex: "fff3e0")) : p.card)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14)
            .stroke(isFail ? Color.orange.opacity(0.35) : Color.clear, lineWidth: 1))
    }
}
