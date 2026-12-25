import SwiftUI
import UIKit

// MARK: - 2×2 核心实时状态（车门与锁 / 发动机 / 车窗 / 车内温度）
struct CoreStatusGrid: View {
    @EnvironmentObject var store: VehicleStore

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            tile(icon: "lock.fill", tone: .blue, title: "车门与锁",
                 value: store.realDoorLock.map { "已上锁" == $0 ? "已上锁" : $0 } ?? "—",
                 green: store.realDoorLock == "已上锁", orange: store.realDoorLock == "已解锁")
            tile(icon: "flame.fill", tone: .orange, title: "发动机",
                 value: store.realEngine ?? "—",
                 green: false, orange: store.realEngine == "运转中")
            tile(icon: "rectangle.on.rectangle", tone: .teal, title: "车窗",
                 value: store.realWindow ?? "—",
                 green: store.realWindow == "已关闭", orange: store.realWindow == "已打开")
            tile(icon: "thermometer", tone: .red, title: "车内温度",
                 value: store.realCabinTemp.map { "\(Int($0.rounded()))°C" } ?? "—°C",
                 green: false, orange: false)
        }
    }

    private func tile(icon: String, tone: Tone, title: String, value: String, green: Bool, orange: Bool) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(tone.color)
                .frame(width: 30, height: 30)
                .background(tone.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    if green || orange {
                        Circle().fill(green ? Color.green : Color.orange).frame(width: 6, height: 6)
                    }
                    Text(value).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 11).padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    enum Tone {
        case blue, orange, teal, red
        var color: Color {
            switch self {
            case .blue: return .blue
            case .orange: return .orange
            case .teal: return .teal
            case .red: return .red
            }
        }
    }
}

// MARK: - 4×2 常用远程控制（DTSP 真实可用）
struct QuickControlGrid: View {
    @EnvironmentObject var store: VehicleStore
    @State private var toast = ""
    @State private var showToast = false

    private struct Item: Identifiable {
        var id: String { cmd.rawValue }
        let cmd: VehicleCommand
        let title: String
        let icon: String
        let tone: CoreStatusGrid.Tone
    }

    private let items: [Item] = [
        Item(cmd: .lock,        title: "锁车",   icon: "lock.fill",              tone: .blue),
        Item(cmd: .unlock,      title: "解锁",   icon: "lock.open.fill",         tone: .blue),
        Item(cmd: .windowClose, title: "关窗",   icon: "rectangle.on.rectangle", tone: .teal),
        Item(cmd: .windowOpen,  title: "开窗",   icon: "wind",                   tone: .teal),
        Item(cmd: .tailgate,    title: "后备箱", icon: "arrow.up.circle.fill",   tone: .blue),
        Item(cmd: .airOn,       title: "空调",   icon: "snowflake",              tone: .teal),
        Item(cmd: .findCar,     title: "寻车",   icon: "speaker.wave.2.fill",    tone: .orange),
        Item(cmd: .start,       title: "发动机", icon: "power.circle.fill",      tone: .orange),
    ]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(items) { item in
                Button {
                    Task {
                        await store.perform(item.cmd)
                        toast = store.lastResult
                        showToast = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { showToast = false }
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(item.tone.color)
                            .frame(width: 30, height: 30)
                            .background(item.tone.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
                        Text(item.title).font(.system(size: 10.5, weight: .medium)).foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .disabled(store.isBusy)
            }
        }
        .overlay(alignment: .bottom) {
            if showToast {
                Text(toast)
                    .font(.system(size: 11))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color.black.opacity(0.8), in: Capsule())
                    .padding(.bottom, -52)
                    .transition(.opacity)
            }
        }
    }
}

// MARK: - 实时位置卡（高德导航）
struct LocationCard: View {
    @EnvironmentObject var store: VehicleStore
    @State private var showRaw = false

    private var coord: (Double, Double)? { store.realLatLon }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                mapPlaceholder
                    .frame(height: 82)
                HStack {
                    Text(coord == nil ? "📍 停车位置 · 待定位" : "📍 停车位置 · 已定位")
                        .font(.system(size: 9.5, weight: .semibold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.regularMaterial, in: Capsule())
                    Spacer()
                    Button {
                        Task { await store.refreshLocation(); showRaw = true }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 24, height: 24)
                            .background(.regularMaterial, in: Circle())
                    }.buttonStyle(.plain)
                }
                .padding(8)
                if coord != nil {
                    Text("瑞虎 9 在此")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Color.blue, in: Capsule())
                        .padding(.top, 42)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .allowsHitTesting(false)
                }
            }
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(coord == nil ? "暂无车辆坐标" : "\(store.weatherCity) · 车辆位置")
                        .font(.system(size: 11.5, weight: .semibold))
                    if let c = coord {
                        Text(String(format: "%.4f, %.4f · 车况读取", c.0, c.1))
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                    } else {
                        Text("点右上角刷新下发定位")
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let c = coord {
                    Button {
                        openNav(lat: c.0, lon: c.1)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "navigation.fill").font(.system(size: 10))
                            Text("导航")
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color.blue, in: Capsule())
                    }.buttonStyle(.plain)
                } else {
                    Button {
                        Task { await store.refreshLocation(); showRaw = true }
                    } label: {
                        Text("刷新定位").font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.blue).padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Color.blue.opacity(0.12), in: Capsule())
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 11).padding(.vertical, 8)
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .sheet(isPresented: $showRaw) {
            NavigationView {
                ScrollView {
                    Text(store.locationText.isEmpty ? "暂无数据" : store.locationText)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
                .navigationTitle("车辆定位")
                .navigationBarItems(trailing: Button("完成") { showRaw = false })
            }.navigationViewStyle(.stack)
        }
    }

    private var mapPlaceholder: some View {
        ZStack {
            Rectangle().fill(Color(.systemGray5))
            Path { p in
                let w: CGFloat = 320, h: CGFloat = 82
                p.move(to: CGPoint(x: -10, y: 26)); p.addLine(to: CGPoint(x: w + 10, y: 34))
                p.move(to: CGPoint(x: -10, y: 74)); p.addLine(to: CGPoint(x: w + 10, y: 66))
                p.move(to: CGPoint(x: 60, y: -10)); p.addLine(to: CGPoint(x: 72, y: h + 10))
                p.move(to: CGPoint(x: 210, y: -10)); p.addLine(to: CGPoint(x: 198, y: h + 10))
            }
            .stroke(Color.white.opacity(0.9), lineWidth: 7)
            Path { p in
                let w: CGFloat = 320, h: CGFloat = 82
                p.move(to: CGPoint(x: -10, y: 26)); p.addLine(to: CGPoint(x: w + 10, y: 34))
                p.move(to: CGPoint(x: -10, y: 74)); p.addLine(to: CGPoint(x: w + 10, y: 66))
                p.move(to: CGPoint(x: 60, y: -10)); p.addLine(to: CGPoint(x: 72, y: h + 10))
                p.move(to: CGPoint(x: 210, y: -10)); p.addLine(to: CGPoint(x: 198, y: h + 10))
            }
            .stroke(Color(.systemGray4), lineWidth: 2)
        }
    }

    private func openNav(lat: Double, lon: Double) {
        let s = "https://uri.amap.com/marker?position=\(lon),\(lat)&name=Chery&coordinate=gaode&callnative=1"
        guard let u = URL(string: s) else { return }
        UIApplication.shared.open(u)
    }
}

// MARK: - 车况分组行
struct StatusRow: View {
    let icon: String
    let tone: Color
    let title: String
    var value: String = "—"

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(tone)
                .frame(width: 28, height: 28)
                .background(tone.opacity(0.13), in: RoundedRectangle(cornerRadius: 7))
            Text(title).font(.system(size: 14)).foregroundStyle(.primary)
            Spacer()
            Text(value).font(.system(size: 13, weight: .medium)).foregroundStyle(value == "—" ? .secondary : .primary)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(Color(.secondarySystemGroupedBackground))
    }
}

// MARK: - 常驻指令回执（含完整错误，可复制）
struct ReceiptBanner: View {
    @EnvironmentObject var store: VehicleStore
    @State private var copied = false

    private var isFail: Bool {
        store.lastResult.contains("失败") || store.lastResult.contains("超时") || store.lastResult.contains("拒绝")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: isFail ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundColor(isFail ? .orange : .green)
                Text("最近指令回执").font(.system(size: 12, weight: .semibold))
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
                    .font(.system(size: 10, weight: .semibold)).foregroundColor(.blue)
                }.buttonStyle(.plain)
            }
            Text(store.lastResult)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(isFail ? .orange : .primary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Text(store.status)
                .font(.system(size: 10)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
