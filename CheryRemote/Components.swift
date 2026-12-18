import SwiftUI
import UIKit

// MARK: - 车模卡片（瑞虎 9）
struct HeroCarCard: View {
    let height: CGFloat
    init(height: CGFloat = 172) { self.height = height }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let img = UIImage(named: "tiger9_hero") {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(height: height)
                    .clipped()
            } else {
                LinearGradient(colors: [Color(hex: "123456"), Color(hex: "0a1b33")], startPoint: .top, endPoint: .bottom)
                    .frame(height: height)
            }
            // 顶部暗化遮罩
            LinearGradient(colors: [Color.black.opacity(0.26), Color.clear, Color.clear, Color.black.opacity(0.04)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: height)
                .allowsHitTesting(false)

            VStack {
                HStack {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text("未设置胎压警示值 · 点击设置")
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Color(hex: "c47a10"))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.88)))
                    Spacer()
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                        Text("全屏")
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Color(hex: "334455"))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.88)))
                }
                Spacer()
                HStack {
                    Text("☀ 晴朗 · 日间试驾")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.6), radius: 3, x: 0, y: 1)
                    Spacer()
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(hex: "445566"))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color.white.opacity(0.85)))
                }
            }
            .padding(11)
        }
        .frame(height: height)
        .cornerRadius(18)
        .shadow(color: Color.black.opacity(0.15), radius: 10, x: 0, y: 6)
    }
}

// MARK: - 数据条（油量 / 续航 / 里程 / 状态）
struct DataBar: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    private func fmt(_ v: Double?, digits: Int = 0) -> String {
        guard let v = v else { return "—" }
        return digits == 0 ? "\(Int(v.rounded()))" : String(format: "%.\(digits)f", v)
    }

    var body: some View {
        HStack(spacing: 0) {
            cell(num: fmt(store.realFuel), unit: store.realFuel == nil ? "" : "%", label: "油量/电量 %")
            sep
            cell(num: fmt(store.realRange), unit: "", label: "续航 km")
            sep
            cell(num: fmt(store.realOdometer), unit: "", label: "里程 km")
            sep
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Circle().fill(store.hasState ? Color.green : Color.orange).frame(width: 6, height: 6)
                    Text(store.hasState ? "已读取" : "未读取")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(store.hasState ? p.green : .orange)
                }
                Text("车况数据").font(.system(size: 10)).foregroundColor(p.textSecondary)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 13)
        .background(p.card)
        .cornerRadius(15)
        .shadow(color: p.cardShadow, radius: 8, x: 0, y: 3)
    }

    private func cell(num: String, unit: String, label: String) -> some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(num).font(.system(size: 20, weight: .heavy))
                if !unit.isEmpty { Text(unit).font(.system(size: 10, weight: .semibold)) }
            }
            Text(label).font(.system(size: 10)).foregroundColor(p.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var sep: some View {
        Rectangle().fill(p.divider).frame(width: 1, height: 30)
    }
}

// MARK: - 低温提醒条
struct TipBar: View {
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "thermometer.sun")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(p.blue)
                .frame(width: 26, height: 26)
                .background(p.tipIconBg)
                .cornerRadius(8)
            VStack(alignment: .leading, spacing: 2) {
                Text(compact ? "☀ 晴朗 · 日间试驾" : "5°C · 低温　气温偏低，提前暖…")
                    .font(.system(size: 11, weight: .bold))
                Text("一键执行：远程启动 → 开启空调 → 前挡除霜")
                    .font(.system(size: 9))
                    .foregroundColor(p.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text("提前暖车")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(LinearGradient(colors: [Color(hex: "4f8bff"), Color(hex: "3f7bf0")], startPoint: .leading, endPoint: .trailing))
                .cornerRadius(14)
        }
        .padding(9)
        .background(p.tipBg)
        .cornerRadius(13)
    }
}

// MARK: - 功能格
struct FunctionCell: View {
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    let icon: String
    let tone: String
    let name: String
    let sub: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    let t = p.tone(tone)
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(t.1)
                        .frame(width: 38, height: 38)
                        .background(t.0)
                        .cornerRadius(12)
                    if on {
                        VStack {
                            HStack {
                                Spacer()
                                Circle().fill(Color.green).frame(width: 6, height: 6)
                                    .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 1.5))
                            }
                            Spacer()
                        }
                        .frame(width: 38, height: 38)
                    }
                }
                Text(name).font(.system(size: 11, weight: .bold)).foregroundColor(p.text)
                Text(sub).font(.system(size: 8)).foregroundColor(p.textSecondary)
                    .frame(height: 10)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(p.card)
            .cornerRadius(14)
            .shadow(color: p.cardShadow, radius: 6, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 底部悬浮标签栏
enum MainTab: Int, CaseIterable {
    case car = 0, scene = 1, mine = 2
}

struct BottomTabBar: View {
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    @Binding var selection: MainTab

    var body: some View {
        HStack(spacing: 0) {
            tabItem(icon: "car.fill", label: "整车", tab: .car)
            tabItem(icon: "square.grid.2x2.fill", label: "场景", tab: .scene)
            tabItem(icon: "person.crop.circle.fill", label: "我的", tab: .mine)
        }
        .padding(.horizontal, 6).padding(.vertical, 5)
        .background(
            Capsule()
                .fill(scheme == .dark ? Color(hex: "1c283a").opacity(0.94) : Color.white.opacity(0.92))
        )
        .overlay(
            Capsule().stroke(scheme == .dark ? Color.white.opacity(0.06) : Color.white, lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(scheme == .dark ? 0.5 : 0.18), radius: 16, x: 0, y: 8)
        .padding(.horizontal, 44)
    }

    private func tabItem(icon: String, label: String, tab: MainTab) -> some View {
        Button { selection = tab } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 38, height: 26)
                    .background(selection == tab ? (scheme == .dark ? Color(hex: "26385a") : Color(hex: "e3edff")) : Color.clear)
                    .cornerRadius(13)
                Text(label).font(.system(size: 9, weight: .medium))
            }
            .foregroundColor(selection == tab ? p.accent : p.textSecondary)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}
