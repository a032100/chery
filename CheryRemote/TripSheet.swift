import SwiftUI
import UIKit
import CheryVehicleSDK

// MARK: - 行程卡片页（结构化展示最近一次行程 + GPS 轨迹）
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

    // 轨迹点：points 数组里每项的 lat / lon（兼容字符串和数字）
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

    // 摘要字段（兼容截图里的 consumeTime/consumeTimeSum/distance/distanceSum）
    private var consumeTime: String { txt(store.lastTripJSON, ["consumeTime", "duration", "time"]) }
    private var consumeSum: String { txt(store.lastTripJSON, ["consumeTimeSum", "totalTime", "durationSum"]) }
    private var distance: String { txt(store.lastTripJSON, ["distance", "mileage"]) }
    private var distanceSum: String { txt(store.lastTripJSON, ["distanceSum", "totalMileage", "mileageSum"]) }
    private var endTime: String { txt(store.lastTripDetailJSON, ["endTime", "end_time", "time"]) }
    private var detailMileage: String { txt(store.lastTripDetailJSON, ["mileage", "distance"]) }

    private var hasData: Bool { store.lastTripJSON != nil || store.lastTripDetailJSON != nil }

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    if hasData {
                        summaryCard
                        if !points.isEmpty { trackCard }
                        detailCard
                        amapButton
                    } else {
                        emptyView
                    }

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
    }

    // 最近行程摘要
    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "car.fill").font(.system(size: 14, weight: .bold))
                Text("最近一次行程").font(.system(size: 14, weight: .heavy))
                Spacer()
                if !endTime.isEmpty {
                    Text(endTime).font(.system(size: 10)).foregroundColor(p.textSecondary)
                }
            }
            HStack(spacing: 0) {
                stat(value: cleanNum(distance.isEmpty ? detailMileage : distance), unit: "km", label: "本次里程", tone: "blue")
                sep
                stat(value: cleanNum(consumeTime), unit: "", label: "行驶时长", tone: "green")
            }
            Divider().background(p.divider)
            HStack(spacing: 0) {
                stat(value: cleanNum(distanceSum), unit: "km", label: "累计里程", tone: "orange")
                sep
                stat(value: cleanNum(consumeSum), unit: "", label: "累计时长", tone: "purple")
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
                Text(value.isEmpty ? "—" : value).font(.system(size: 22, weight: .heavy)).foregroundColor(c)
                if !unit.isEmpty { Text(unit).font(.system(size: 11, weight: .semibold)).foregroundColor(c) }
            }
            Text(label).font(.system(size: 10)).foregroundColor(p.textSecondary)
        }.frame(maxWidth: .infinity)
    }
    private var sep: some View { Rectangle().fill(p.divider).frame(width: 1, height: 34) }

    // GPS 轨迹示意图（纯 SwiftUI 绘制，缩放到画布内）
    private var trackCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "map.fill").font(.system(size: 13, weight: .bold)).foregroundColor(p.blue)
                Text("行驶轨迹").font(.system(size: 13, weight: .heavy))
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
            Text("行程详情").font(.system(size: 13, weight: .heavy))
            if !endTime.isEmpty { row(icon: "clock", title: "结束时间", value: endTime) }
            if !detailMileage.isEmpty { row(icon: "ruler", title: "行驶里程", value: cleanNum(detailMileage) + " km") }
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

    private var emptyView: some View {
        VStack(spacing: 10) {
            Image(systemName: "book.closed").font(.system(size: 40)).foregroundColor(p.textSecondary)
            Text("暂无行程数据").font(.system(size: 14, weight: .bold))
            Text("点「行程记录」后服务器返回为空，可展开下方原始数据查看原因").font(.system(size: 11)).foregroundColor(p.textSecondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 50)
    }

    // 去掉时长里的多余空格，数字保留
    private func cleanNum(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines)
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
