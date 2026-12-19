import SwiftUI
import UIKit
import CheryVehicleSDK

// MARK: - 行程卡片页（15 天列表 + 累计汇总 + 最近一次 GPS 轨迹）
struct TripSheet: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    @State private var showRaw = false

    // 从原始 JSON 里安全取文本
    private func txt(_ j: JSON?, _ keys: [String]) -> String {
        guard let j = j else { return "" }
        for k in keys { let t = j[k].text; if !t.isEmpty { return t } }
        return ""
    }

    // 最近一次行程的轨迹点（用于最近一天的轨迹图）
    private var points: [(lat: Double, lon: Double)] {
        guard let j = store.lastTripDetailJSON else { return [] }
        let arr = j["points"].array ?? j.array ?? []
        var out: [(Double, Double)] = []
        for item in arr {
            let lat = item["lat"].text
            let lon = item["lon"].text
            if let la = Double(lat), let lo = Double(lon), la != 0 || lo != 0 {
                out.append((la, lo))
            }
        }
        return out
    }

    private var endTime: String { txt(store.lastTripDetailJSON, ["endTime", "end_time", "time"]) }
    private var hasData: Bool { !store.tripEntries.isEmpty || store.lastTripJSON != nil || store.lastTripDetailJSON != nil }

    // 最近 15 天日期键（含今天，从新到旧）
    private var last15DayKeys: [String] {
        let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd"
        let cal = Calendar.current
        return (0..<15).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: -i, to: Date()) else { return nil }
            return fmt.string(from: d)
        }
    }

    private func entry(for day: String) -> TripEntry? { store.tripEntries.first { $0.dayKey == day } }

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    summaryCard

                    // 15 天列表
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: "calendar").font(.system(size: 13, weight: .bold)).foregroundColor(p.blue)
                            Text("最近 15 天行程").font(.system(size: 13, weight: .heavy))
                            Spacer()
                            Text("已记录 \(store.tripEntries.count) 天").font(.system(size: 10)).foregroundColor(p.textSecondary)
                        }
                        Text("行程由车辆服务器返回后按天本地累积；服务端仅提供最近一次行程，历史天需App在运行期间持续记录才会逐步补齐。")
                            .font(.system(size: 9)).foregroundColor(p.textSecondary).fixedSize(horizontal: false, vertical: true)

                        ForEach(last15DayKeys, id: \.self) { day in
                            dayRow(day)
                        }
                    }
                    .padding(14)
                    .background(p.card).cornerRadius(16)
                    .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)

                    // 最近一次轨迹（仅最新有坐标的行程）
                    if !points.isEmpty {
                        trackCard
                        detailCard
                        amapButton
                    }

                    if !hasData { emptyHint }

                    // 原始数据（可折叠，便于诊断）
                    DisclosureGroup(isExpanded: $showRaw) {
                        Text(store.tripRecordsText)
                            .font(.system(size: 10, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 8)
                    } label: {
                        Text("查看服务器原始数据").font(.system(size: 12, weight: .semibold)).foregroundColor(p.textSecondary)
                    }
                    .padding(14)
                    .background(p.card).cornerRadius(14)
                }
                .padding(16)
            }
            .background(p.sceneBg.ignoresSafeArea())
            .navigationTitle("行程记录")
            .navigationBarItems(trailing: Button {
                UIPasteboard.general.string = store.tripRecordsText
            } label: { Text("复制") })
        }
        .navigationViewStyle(.stack)
        .onAppear { store.loadCachedTrips() }
    }

    // 累计汇总
    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "chart.bar.fill").font(.system(size: 14, weight: .bold))
                Text("行程汇总").font(.system(size: 14, weight: .heavy))
                Spacer()
                if !endTime.isEmpty {
                    Text("最近 " + String(endTime.prefix(10))).font(.system(size: 10)).foregroundColor(p.textSecondary)
                }
            }
            HStack(spacing: 0) {
                stat(value: store.tripTotalDistance > 0 ? String(format: "%.1f", store.tripTotalDistance) : "—",
                     unit: "km", label: "累计里程", tone: "blue")
                sep
                stat(value: store.tripTotalDurationText.isEmpty ? "—" : store.tripTotalDurationText,
                     unit: "", label: "累计时长", tone: "green")
            }
            Divider().background(p.divider)
            HStack(spacing: 0) {
                stat(value: "\(store.tripEntries.count)", unit: "天", label: "已记录行程", tone: "orange")
                sep
                stat(value: store.tripEntries.isEmpty ? "—" : String(format: "%.0f", store.tripEntries.reduce(0) { $0 + $1.distanceKm }),
                     unit: "km", label: "本地累计里程", tone: "purple")
            }
        }
        .padding(16)
        .background(p.card).cornerRadius(16)
        .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)
    }

    private func stat(value: String, unit: String, label: String, tone: String) -> some View {
        let c = p.tone(tone).1
        return VStack(spacing: 3) {
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text(value).font(.system(size: 20, weight: .heavy)).foregroundColor(c).lineLimit(1)
                if !unit.isEmpty { Text(unit).font(.system(size: 10, weight: .semibold)).foregroundColor(c) }
            }
            Text(label).font(.system(size: 10)).foregroundColor(p.textSecondary)
        }.frame(maxWidth: .infinity)
    }
    private var sep: some View { Rectangle().fill(p.divider).frame(width: 1, height: 32) }

    // 单日行
    private func dayRow(_ day: String) -> some View {
        let e = entry(for: day)
        let isToday = day == last15DayKeys.first
        return HStack(spacing: 10) {
            VStack(spacing: 2) {
                Text(dayDisplay(day)).font(.system(size: 13, weight: .bold)).foregroundColor(e == nil ? p.textSecondary : p.text)
                Text(isToday ? "今天" : weekday(day)).font(.system(size: 9)).foregroundColor(p.textSecondary)
            }.frame(width: 46)
            Rectangle().fill(e == nil ? p.divider : p.blue).frame(width: 3).cornerRadius(1.5)
            if let e = e {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(format: "%.1f km", e.distanceKm)).font(.system(size: 13, weight: .heavy))
                    Text("\(e.startTime) 出发 · \(formatDur(e.durationMin))").font(.system(size: 9)).foregroundColor(p.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundColor(p.textSecondary)
            } else {
                Text("当日无行程记录").font(.system(size: 11)).foregroundColor(p.textSecondary)
                Spacer()
            }
        }
        .padding(.vertical, 9).padding(.horizontal, 4)
    }

    private func dayDisplay(_ day: String) -> String {
        let parts = day.split(separator: "-")
        guard parts.count == 3 else { return day }
        return "\(parts[1])/\(parts[2])"
    }
    private func weekday(_ day: String) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: day) else { return "" }
        let names = ["周日","周一","周二","周三","周四","周五","周六"]
        let cal = Calendar.current
        return names[cal.component(.weekday, from: d) - 1]
    }
    private func formatDur(_ min: Double) -> String {
        if min <= 0 { return "时长未知" }
        let h = Int(min) / 60, m = Int(min) % 60
        return h > 0 ? "\(h)小时\(m)分" : "\(m)分钟"
    }

    // GPS 轨迹示意图
    private var trackCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "map.fill").font(.system(size: 13, weight: .bold)).foregroundColor(p.blue)
                Text("最近一次行程轨迹").font(.system(size: 13, weight: .heavy))
                Spacer()
                Text("\(points.count) 个定位点").font(.system(size: 10)).foregroundColor(p.textSecondary)
            }
            TrackPath(points: points, lineColor: p.blue, startColor: p.green, endColor: p.warning)
                .frame(height: 190)
                .background(scheme == .dark ? Color(hex: "0f1a2c") : Color(hex: "eef4fb"))
                .cornerRadius(12)
            HStack(spacing: 14) {
                HStack(spacing: 5) { Circle().fill(p.green).frame(width: 7, height: 7); Text("起点").font(.system(size: 10)).foregroundColor(p.textSecondary) }
                HStack(spacing: 5) { Circle().fill(p.warning).frame(width: 7, height: 7); Text("终点").font(.system(size: 10)).foregroundColor(p.textSecondary) }
            }
        }
        .padding(14)
        .background(p.card).cornerRadius(16)
        .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)
    }

    private var detailCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("最近行程详情").font(.system(size: 13, weight: .heavy))
            if !endTime.isEmpty { row(icon: "clock", title: "结束时间", value: endTime) }
            if !points.isEmpty {
                let first = points.first!
                let last = points.last!
                row(icon: "mappin.circle", title: "起点", value: String(format: "%.5f, %.5f", first.lat, first.lon))
                row(icon: "mappin.circle.fill", title: "终点", value: String(format: "%.5f, %.5f", last.lat, last.lon))
            }
        }
        .padding(14)
        .background(p.card).cornerRadius(16)
        .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)
    }

    private func row(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 12)).foregroundColor(p.blue).frame(width: 18)
            Text(title).font(.system(size: 11)).foregroundColor(p.textSecondary)
            Spacer()
            Text(value).font(.system(size: 11, weight: .semibold)).lineLimit(1)
        }
    }

    private var amapButton: some View {
        Button {
            guard let first = points.first, let last = points.last else { return }
            let url = "https://uri.amap.com/navigation?from=\(first.lon),\(first.lat),起点&to=\(last.lon),\(last.lat),终点&mode=car&coordinate=gaode"
            if let u = URL(string: url.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? url) {
                UIApplication.shared.open(u)
            }
        } label: {
            HStack {
                Image(systemName: "navigation")
                Text("用高德地图查看这段行程")
            }
            .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
            .frame(maxWidth: .infinity).padding(.vertical, 13)
            .background(LinearGradient(colors: [Color(hex: "5b9bff"), Color(hex: "3f7bf0")], startPoint: .leading, endPoint: .trailing))
            .cornerRadius(14)
        }.buttonStyle(.plain)
    }

    private var emptyHint: some View {
        VStack(spacing: 8) {
            Image(systemName: "book.closed").font(.system(size: 34)).foregroundColor(p.textSecondary)
            Text("暂无行程数据").font(.system(size: 13, weight: .bold))
            Text("点「行程记录」读取服务器最近行程；每次读取都会把真实行程按天存下来，逐步凑齐 15 天。")
                .font(.system(size: 11)).foregroundColor(p.textSecondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 30)
    }
}

// MARK: - 轨迹绘制（把经纬度映射到画布）
struct TrackPath: View {
    let points: [(lat: Double, lon: Double)]
    let lineColor: Color
    let startColor: Color
    let endColor: Color

    // 把经纬度数组映射到画布坐标，抽成静态函数避免闭包内类型推断过重
    private static func mapped(_ points: [(lat: Double, lon: Double)], w: CGFloat, h: CGFloat) -> [CGPoint] {
        guard points.count >= 2 else { return [] }
        let lats = points.map { $0.lat }
        let lons = points.map { $0.lon }
        let minLa = lats.min() ?? 0, maxLa = lats.max() ?? 0
        let minLo = lons.min() ?? 0, maxLo = lons.max() ?? 0
        let spanLa = max(maxLa - minLa, 0.00001)
        let spanLo = max(maxLo - minLo, 0.00001)
        let pad: CGFloat = 22
        return points.map { pt in
            let x = pad + CGFloat((pt.lon - minLo) / spanLo) * (w - pad * 2)
            let y = h - pad - CGFloat((pt.lat - minLa) / spanLa) * (h - pad * 2)
            return CGPoint(x: x, y: y)
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if points.count >= 2 {
                    let w = geo.size.width
                    let h = geo.size.height
                    let pts = TrackPath.mapped(points, w: w, h: h)

                    Path { path in
                        for i in 1..<4 {
                            let x = w / 4 * CGFloat(i)
                            path.move(to: CGPoint(x: x, y: 0))
                            path.addLine(to: CGPoint(x: x, y: h))
                            let y = h / 4 * CGFloat(i)
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: w, y: y))
                        }
                    }.stroke(Color.gray.opacity(0.12))

                    Path { path in
                        if let first = pts.first {
                            path.move(to: first)
                            for pt in pts.dropFirst() { path.addLine(to: pt) }
                        }
                    }.stroke(lineColor.opacity(0.85), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

                    if let first = pts.first, let last = pts.last {
                        Circle().fill(startColor).frame(width: 12, height: 12).position(first)
                        Circle().fill(endColor).frame(width: 12, height: 12).position(last)
                    }
                } else {
                    Text("轨迹点不足").font(.system(size: 11)).foregroundColor(.gray)
                }
            }
        }
    }
}
