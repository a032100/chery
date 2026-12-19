import SwiftUI
import UIKit

// MARK: - 车模卡片（瑞虎 9）
struct HeroCarCard: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    let height: CGFloat
    init(height: CGFloat = 172) { self.height = height }

    // 胎压警示阈值（0=不提醒），全 App 共享
    @AppStorage("tyreWarnBar") private var tyreWarnBar: Double = 0
    @State private var showTyreSetting = false
    @State private var showFullscreen = false
    @State private var showCustomize = false

    private var carImage: UIImage? { UIImage(named: "tiger9_hero") }

    private var weatherLabel: String {
        let t = store.weatherTemp.map { String($0) + "° " } ?? ""
        return t + store.weatherDesc
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let img = carImage {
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
                    // 左上：胎压警示值设置
                    Button { showTyreSetting = true } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text(tyreWarnBar > 0 ? "胎压警示 \(String(format: "%.1f", tyreWarnBar))bar · 点击改"
                                                 : "未设置胎压警示值 · 点击设置")
                        }
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(Color(hex: "c47a10"))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.88)))
                    }.buttonStyle(.plain)
                    Spacer()
                    // 右上：全屏看车模
                    Button { showFullscreen = true } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                            Text("全屏")
                        }
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(Color(hex: "334455"))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.88)))
                    }.buttonStyle(.plain)
                }
                Spacer()
                HStack {
                    // 左下：实时天气 + 温度
                    HStack(spacing: 5) {
                        Image(systemName: VehicleStore.weatherIcon(store.weatherCode))
                        Text(weatherLabel)
                        Text("· \(store.weatherCity)")
                            .foregroundColor(.white.opacity(0.85))
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.6), radius: 3, x: 0, y: 1)
                    Spacer()
                    // 右下：卡片设置（天气城市）
                    Button { showCustomize = true } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(hex: "445566"))
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Color.white.opacity(0.85)))
                    }.buttonStyle(.plain)
                }
            }
            .padding(11)
        }
        .frame(height: height)
        .cornerRadius(18)
        .shadow(color: Color.black.opacity(0.15), radius: 10, x: 0, y: 6)
        .actionSheet(isPresented: $showTyreSetting) {
            ActionSheet(
                title: Text("胎压警示值"),
                message: Text("四轮胎压低于该值时，状态页会标橙提醒。\n当前：\(tyreWarnBar > 0 ? String(format: "%.1f", tyreWarnBar) + " bar" : "未设置")"),
                buttons: [
                    .default(Text("关闭提醒"), action: { tyreWarnBar = 0 }),
                    .default(Text("2.2 bar"), action: { tyreWarnBar = 2.2 }),
                    .default(Text("2.3 bar"), action: { tyreWarnBar = 2.3 }),
                    .default(Text("2.4 bar"), action: { tyreWarnBar = 2.4 }),
                    .default(Text("2.5 bar"), action: { tyreWarnBar = 2.5 }),
                    .cancel(Text("取消"))
                ]
            )
        }
        .fullScreenCover(isPresented: $showFullscreen) {
            FullscreenCarView()
        }
        .sheet(isPresented: $showCustomize) {
            WeatherCitySheet()
        }
    }
}

// MARK: - 全屏车模
struct FullscreenCarView: View {
    @Environment(\.presentationMode) private var presentation
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let img = UIImage(named: "tiger9_hero") {
                Image(uiImage: img).resizable().scaledToFit().padding()
            }
            VStack {
                HStack {
                    Spacer()
                    Button { presentation.wrappedValue.dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 28)).foregroundColor(.white.opacity(0.9))
                    }.padding(20)
                }
                Spacer()
                Text("瑞虎 9 · 点击右上角关闭").font(.system(size: 11)).foregroundColor(.white.opacity(0.6)).padding(.bottom, 30)
            }
        }
    }
}

// MARK: - 天气城市设置
struct WeatherCitySheet: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.presentationMode) private var presentation
    private let cities: [(String, Double, Double)] = [
        ("太原", 37.87, 112.55), ("北京", 39.90, 116.40), ("上海", 31.23, 121.47),
        ("广州", 23.13, 113.26), ("深圳", 22.54, 114.06), ("成都", 30.57, 104.07),
        ("郑州", 34.75, 113.63), ("西安", 34.34, 108.94), ("武汉", 30.59, 114.30),
        ("杭州", 30.27, 120.15)
    ]
    @State private var customLat = ""
    @State private var customLon = ""

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("选择城市（天气随位置更新）")) {
                    ForEach(cities, id: \.0) { city in
                        Button {
                            store.setWeatherCity(city.0, lat: city.1, lon: city.2)
                            presentation.wrappedValue.dismiss()
                        } label: {
                            HStack {
                                Image(systemName: "location.fill").foregroundColor(.blue)
                                Text(city.0).foregroundColor(.primary)
                                Spacer()
                                if store.weatherCity == city.0 {
                                    Image(systemName: "checkmark").foregroundColor(.green)
                                }
                            }
                        }
                    }
                }
                Section(header: Text("自定义经纬度")) {
                    TextField("纬度，如 37.87", text: $customLat).keyboardType(.decimalPad)
                    TextField("经度，如 112.55", text: $customLon).keyboardType(.decimalPad)
                    Button {
                        if let la = Double(customLat), let lo = Double(customLon) {
                            store.setWeatherCity("自定义", lat: la, lon: lo)
                            presentation.wrappedValue.dismiss()
                        }
                    } label: {
                        HStack { Spacer(); Text("应用并显示实时天气"); Spacer() }
                    }
                }
                Section(header: Text("当前")) {
                    HStack {
                        Text("\(store.weatherCity) · \(store.weatherLat, specifier: "%.2f"), \(store.weatherLon, specifier: "%.2f")")
                            .font(.system(size: 11)).foregroundColor(.secondary)
                        Spacer()
                        if !store.weatherUpdated.isEmpty {
                            Text("更新 \(store.weatherUpdated)").font(.system(size: 10)).foregroundColor(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("天气城市")
            .navigationBarItems(trailing: Button("完成") { presentation.wrappedValue.dismiss() })
        }
        .navigationViewStyle(.stack)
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

// MARK: - 低温提醒条（实时天气）
struct TipBar: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    var compact: Bool = false

    private var isCold: Bool { (store.weatherTemp ?? 20) <= 10 }

    private var headline: String {
        let t = store.weatherTemp.map { String($0) + "°C" } ?? "--°C"
        if isCold {
            return "\(t) · \(store.weatherDesc)　气温偏低，提前暖车"
        }
        return "\(t) · \(store.weatherDesc)　\(store.weatherCity)实时天气"
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: VehicleStore.weatherIcon(store.weatherCode))
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(isCold ? p.blue : p.warning)
                .frame(width: 26, height: 26)
                .background(p.tipIconBg)
                .cornerRadius(8)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(.system(size: 11, weight: .bold))
                    .lineLimit(1)
                Text("一键执行：远程启动 → 开启空调 → 前挡除霜")
                    .font(.system(size: 9))
                    .foregroundColor(p.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                Task {
                    await store.perform(.start)
                    await store.perform(.airOn)
                    await store.perform(.frontDefrost)
                }
            } label: {
                Text("提前暖车")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(LinearGradient(colors: [Color(hex: "4f8bff"), Color(hex: "3f7bf0")], startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(14)
            }.buttonStyle(.plain)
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
