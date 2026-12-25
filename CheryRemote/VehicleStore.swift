import Foundation
import SwiftUI
import CheryVehicleSDK

// MARK: - 品牌
enum Brand: String, CaseIterable, Identifiable {
    case chery = "奇瑞"
    case zhiyun = "智云互联"
    case jetour = "捷途"
    case qq = "奇瑞 QQ"
    var id: String { rawValue }
}

// MARK: - 车辆指令（覆盖 SDK 可用能力）
enum VehicleCommand: String, CaseIterable, Identifiable {
    // 门窗
    case lock = "锁车"
    case unlock = "解锁"
    case windowOpen = "开窗"
    case windowClose = "关窗"
    case windowVent = "车窗通风"
    case sunroofOpen = "开天窗"
    case sunroofClose = "关天窗"
    case tailgate = "开后备箱"
    case tailgateClose = "关后备箱"
    case frunk = "开前备箱"
    // 空调 / 座舱
    case airOn = "开空调"
    case airOff = "关空调"
    case seatHeat = "座椅加热"
    case seatVent = "座椅通风"
    case frontDefrost = "前挡除霜"
    case rearDefrost = "后窗除霜"
    case rapidHeat = "一键Heating"
    case rapidCold = "一键降温"
    // 启动 / 能源
    case start = "远程启动"
    case stop = "熄火"
    case reserve = "立即备车"
    case chargeStart = "开始充电"
    case chargeStop = "停止充电"
    case batteryHeat = "电池加热"
    // 舒适 / 灯光
    case findCar = "闪灯鸣笛"
    case eagleEye = "鹰眼寻车"
    case welcomeLight = "迎宾灯"
    case lowBeam = "近光灯"
    case steeringHeat = "方向盘加热"
    case sunShade = "遮阳帘"
    // 安全 / 看护
    case sentinel = "哨兵模式"
    case petMode = "宠物模式"
    case theftRemind = "防盗提醒"
    case vehicleInspection = "车辆检测"
    case locate = "车辆定位"
    case wakeup = "唤醒车辆"
    var id: String { rawValue }
}

// 指令分组（用于界面分区展示）
enum CommandGroup: String, CaseIterable, Identifiable {
    case door = "门窗"
    case climate = "空调座舱"
    case energy = "启动能源"
    case comfort = "舒适灯光"
    case safety = "安全看护"
    var id: String { rawValue }
}

extension VehicleCommand {
    var group: CommandGroup {
        switch self {
        case .lock, .unlock, .windowOpen, .windowClose, .windowVent, .sunroofOpen, .sunroofClose, .tailgate, .tailgateClose, .frunk: return .door
        case .airOn, .airOff, .seatHeat, .seatVent, .frontDefrost, .rearDefrost, .rapidHeat, .rapidCold: return .climate
        case .start, .stop, .reserve, .chargeStart, .chargeStop, .batteryHeat: return .energy
        case .findCar, .eagleEye, .welcomeLight, .lowBeam, .steeringHeat, .sunShade: return .comfort
        case .sentinel, .petMode, .theftRemind, .vehicleInspection, .locate, .wakeup: return .safety
        }
    }
}

// MARK: - 车辆行
struct VehicleRow: Identifiable, Hashable {
    let vin: String
    let label: String
    var id: String { vin }
}

// MARK: - 单条行程（本地累积，用于拼 15 天列表）
struct TripEntry: Codable, Identifiable, Hashable {
    var id: String { dayKey + "_" + (startTime.isEmpty ? start : startTime) }
    var dayKey: String      // yyyy-MM-dd
    var start: String       // 原始开始时间
    var startTime: String   // 标准化 HH:mm
    var distanceKm: Double
    var durationMin: Double
    var endLat: Double?
    var endLon: Double?
}

// MARK: - 行程本地存储（按 VIN 分组，只保留最近 15 天）
final class TripHistoryStore {
    static let shared = TripHistoryStore()
    private let key = "tripHistoryByVIN"
    private let maxDays = 15

    func load(vin: String) -> [TripEntry] {
        guard let d = UserDefaults.standard.data(forKey: key),
              let all = try? JSONDecoder().decode([String: [TripEntry]].self, from: d),
              let list = all[vin] else { return [] }
        return list
    }
    func save(vin: String, list: [TripEntry]) {
        var all: [String: [TripEntry]] = (try? JSONDecoder().decode([String: [TripEntry]].self,
            from: UserDefaults.standard.data(forKey: key) ?? Data())) ?? [:]
        all[vin] = Array(list.suffix(maxDays))
        if let d = try? JSONEncoder().encode(all) { UserDefaults.standard.set(d, forKey: key) }
    }
    /// 把一次行程并入历史：同一天+同一开始时间视为同一条，更新之
    func upsert(vin: String, entry: TripEntry) {
        var list = load(vin: vin)
        if let idx = list.firstIndex(where: { $0.dayKey == entry.dayKey && $0.start == entry.start }) {
            list[idx] = entry
        } else {
            list.append(entry)
        }
        list.sort { a, b in
            if a.dayKey != b.dayKey { return a.dayKey > b.dayKey }
            return a.start > b.start
        }
        // 只留最近 15 个不同日期
        var seen = Set<String>(); var kept: [TripEntry] = []
        for e in list where seen.insert(e.dayKey).inserted {
            kept.append(e)
            if seen.count >= maxDays { break }
        }
        save(vin: vin, list: kept)
    }
}

// MARK: - 状态仓库
@MainActor
final class VehicleStore: ObservableObject {
    @Published var brand: Brand = .chery
    @Published var phone = ""
    @Published var password = ""
    @Published var smsCode = ""
    @Published var deviceCode = ""
    @Published var imageCode = ""
    @Published var pin = ""
    @Published var modelCode = "KX65EV"
    @Published var usePassword = true
    /// 奇瑞车控密码（对应官方 App 的「控制密码」，下发指令时作为 x-Rc-Pwd）
    @Published var controlPassword: String = UserDefaults.standard.string(forKey: "controlPassword") ?? ""

    @Published var status = "请选择品牌并登录"
    @Published var lastResult = "尚无指令回执"
    @Published var isBusy = false
    @Published var loggedIn = false

    @Published var vehicleRows: [VehicleRow] = []
    @Published var selectedVIN = ""
    @Published var stateText = "尚未读取车况"
    @Published var stateJSON: JSON? = nil
    @Published var stateError = ""
    @Published var qqImageBase64 = ""

    // 奇瑞滑块验证
    @Published var showSlider = false
    @Published var sliderHTML = ""
    @Published var sliderSourceURL: URL?
    @Published var sliderBootstrap = ""
    private var sliderSession: SliderSession?

    private let deviceID = UUID().uuidString.replacingOccurrences(of: "-", with: "")
    private var chery: CheryClient?
    private var zhiyun: ZhiyunClient?
    private var jetourAccount: JetourAccountClient?
    private var jetourStsp: JetourSTSPClient?

    // 显式非隔离初始化，避免 SwiftUI 中 @StateObject 创建 @MainActor 对象的编译警告
    nonisolated init() {}

    // MARK: 客户端构造
    private func ensureChery() throws -> CheryClient {
        if let c = chery { return c }
        let c = try CheryClient(config: try Config.bundled())
        chery = c
        return c
    }

    private func ensureJetourAccount() throws -> JetourAccountClient {
        if let a = jetourAccount { return a }
        let a = try JetourAccountClient(deviceId: deviceID)
        jetourAccount = a
        return a
    }

    // MARK: 奇瑞滑块验证
    private func prepareCherySlider() throws {
        guard phone.range(of: "^[0-9]{11}$", options: .regularExpression) != nil else {
            throw CheryError.invalidInput
        }
        let session = try SliderSession(phone: phone)
        // 用 SDK 自带的轻量验证页，通过本地 URL 承载（SDK 允许 localhost）
        let source = URL(string: "http://127.0.0.1:49152/chery_slider.html")!
        let d = try session.prepareLightweight(sourceURL: source)
        sliderSession = session
        sliderHTML = d["html"].text
        sliderBootstrap = d["bootstrap_script"].text
        sliderSourceURL = source
        showSlider = true
    }

    /// WebView 回传 spBridge 消息时调用
    func handleSliderMessage(_ message: String) async {
        guard let s = sliderSession, let source = sliderSourceURL else { return }
        do {
            let result = try s.acceptMessage(message, sourceURL: source)
            if result == "cancelled" {
                showSlider = false
                sliderSession = nil
                status = "已取消滑块验证"
                return
            }
            guard result == "verified" else { return }
            // 滑块通过，取出票据发送短信
            let proof = try s.consume(phone: phone)
            let c = try ensureChery()
            _ = try await c.sendSMSCode(phone: phone, slideVerifyParam: proof)
            showSlider = false
            sliderSession = nil
            status = "短信验证码已发送，请填写后点登录"
        } catch {
            status = "滑块/短信失败：" + describeSMS(error)
        }
    }

    func cancelSlider() {
        showSlider = false
        sliderSession = nil
    }

    // MARK: 获取验证码
    func requestCode() async {
        guard !phone.isEmpty else { status = "请输入手机号"; return }
        isBusy = true
        defer { isBusy = false }
        do {
            switch brand {
            case .chery:
                // 奇瑞短信必须先过腾讯滑块验证，弹出验证页
                try prepareCherySlider()
                status = "请在弹出的窗口完成滑块验证"
                return
            case .zhiyun:
                let z = zhiyun ?? ZhiyunClient(); zhiyun = z
                try await z.sendLoginCode(phone: phone)
            case .jetour:
                let a = try ensureJetourAccount()
                try await a.sendSMS(phone: phone)
            case .qq:
                let c = try ensureChery()
                qqImageBase64 = try await c.qqImageChallenge(phone: phone)
                status = "已获取图形验证码，输入后点「发送短信」"
                return
            }
            status = "验证码请求已发送"
        } catch {
            status = "获取验证码失败：" + describe(error)
        }
    }

    func sendQQSMS() async {
        guard !imageCode.isEmpty else { status = "请输入图形验证码"; return }
        isBusy = true
        defer { isBusy = false }
        do {
            let c = try ensureChery()
            try await c.sendQQSMS(phone: phone, imageCode: imageCode)
            status = "短信验证码已发送"
        } catch {
            status = "发送短信失败：" + describe(error)
        }
    }

    func verifyZhiyunDevice() async {
        guard !deviceCode.isEmpty else { status = "请输入设备验证码"; return }
        isBusy = true
        defer { isBusy = false }
        do {
            let z = zhiyun ?? ZhiyunClient(); zhiyun = z
            try await z.sendDeviceCode(phone: phone)
            try await z.verifyDevice(phone: phone, code: deviceCode)
            status = "设备验证完成，请重新获取登录验证码"
        } catch {
            status = "设备验证失败：" + describe(error)
        }
    }

    // MARK: 登录
    func login() async {
        guard !phone.isEmpty else { status = "请输入手机号"; return }
        isBusy = true
        defer { isBusy = false }
        do {
            switch brand {
            case .chery:
                let c = try ensureChery()
                if usePassword {
                    try await c.login(phone: phone, password: password)
                } else {
                    try await c.loginSMS(phone: phone, code: smsCode)
                }
            case .qq:
                let c = try ensureChery()
                try await c.loginQQSMS(phone: phone, code: smsCode)
            case .zhiyun:
                let z = zhiyun ?? ZhiyunClient(); zhiyun = z
                try await z.login(phone: phone, code: smsCode)
            case .jetour:
                let a = try ensureJetourAccount()
                let session: JSON
                if usePassword {
                    session = try await a.login(phone: phone, password: password)
                } else {
                    session = try await a.loginSMS(phone: phone, code: smsCode)
                }
                jetourStsp = try JetourSTSPClient.fromSession(session)
            }
            // 登录成功后，把已保存的车控密码应用到对应客户端
            if !controlPassword.isEmpty {
                do {
                    if brand == .chery || brand == .qq {
                        try await ensureChery().setControlCredential(controlPassword)
                    }
                } catch { /* 密码无效不阻断登录，发指令时会再次提示 */ }
            }
            loggedIn = true
            status = "登录成功，正在读取车辆…"
            await loadVehicles()
            if !vehicleRows.isEmpty {
                status = "正在读取车况…"
                await loadState()
            }
        } catch {
            status = "登录失败：" + describe(error)
            lastResult = "登录失败：" + describe(error)
        }
    }

    // MARK: 读取车辆
    func loadVehicles() async {
        isBusy = true
        defer { isBusy = false }
        do {
            let list: [JSON]
            switch brand {
            case .chery:
                let c = try ensureChery()
                list = try await c.vehicles()
            case .qq:
                let c = try ensureChery()
                list = try await c.qqVehicles()
            case .zhiyun:
                guard let z = zhiyun else { status = "请先登录"; return }
                list = try await z.vehicles()
            case .jetour:
                guard let s = jetourStsp else { status = "请先登录"; return }
                list = try await s.vehicles()
            }
            vehicleRows = list.map { VehicleRow(vin: vin(of: $0), label: vehicleLabel($0)) }
            if selectedVIN.isEmpty { selectedVIN = vehicleRows.first?.vin ?? "" }
            status = list.isEmpty ? "账号下没有绑定的车辆" : "读取到 \(list.count) 辆车"
            lastResult = list.isEmpty ? "账号下没有读取到车辆，请确认该车已绑定到此账号" : "读取到 \(list.count) 辆车"
        } catch {
            status = "读取车辆失败：" + describe(error)
            lastResult = "读取车辆失败：" + describe(error)
        }
    }

    // MARK: 读取车况
    func loadState() async {
        guard !selectedVIN.isEmpty else { status = "请先选择车辆"; return }
        isBusy = true
        defer { isBusy = false }
        do {
            let value: JSON
            switch brand {
            case .chery:
                guard let c = chery else { status = "请先登录"; return }
                value = try await c.state(vin: selectedVIN)
            case .qq:
                guard let c = chery else { status = "请先登录"; return }
                value = try await c.readNtspState(vin: selectedVIN)
            case .zhiyun:
                guard let z = zhiyun else { status = "请先登录"; return }
                value = try await z.vehicleState(vin: selectedVIN)
            case .jetour:
                guard let s = jetourStsp else { status = "请先登录"; return }
                value = try await s.state(vin: selectedVIN)
            }
            stateJSON = value
            stateText = pretty(value)
            stateError = ""
            status = "车况已更新"
            lastResult = "车况读取成功"
        } catch {
            status = "读取车况失败：" + describe(error)
            stateError = describe(error)
            lastResult = "读取车况失败：" + describe(error)
        }
    }

    // MARK: 查询类数据（行程 / 停车位置 / 权限）
    @Published var tripRecordsText = "尚未读取行程"
    @Published var tripJSON: JSON? = nil
    @Published var lastTripText = "尚未读取行程"
    /// 结构化行程数据（供行程卡片页展示）
    @Published var lastTripJSON: JSON? = nil
    @Published var lastTripDetailJSON: JSON? = nil
    @Published var locationText = "尚未刷新位置"
    @Published var featuresText = "尚未读取权限"
    @Published var permissionJSON: JSON? = nil

    // MARK: 15 天行程列表（本地累积 + 服务端最近一次）
    @Published var tripEntries: [TripEntry] = []
    @Published var tripTotalDistance: Double = 0     // 服务端累计里程（distanceSum）
    @Published var tripTotalDurationText = ""        // 服务端累计时长（consumeTimeSum）

    // MARK: 实时天气（Open-Meteo，免 key）
    @Published var weatherTemp: Int? = nil
    @Published var weatherCode: Int = 0
    @Published var weatherDesc = "天气"
    @Published var weatherCity = UserDefaults.standard.string(forKey: "weatherCity") ?? "太原"
    @Published var weatherLat = UserDefaults.standard.double(forKey: "weatherLat") == 0 ? 37.87 : UserDefaults.standard.double(forKey: "weatherLat")
    @Published var weatherLon = UserDefaults.standard.double(forKey: "weatherLon") == 0 ? 112.55 : UserDefaults.standard.double(forKey: "weatherLon")
    @Published var weatherUpdated = ""

    /// 读取行程记录：不同平台开放的接口不同，逐个尝试，凡有数据就展示
    func loadTripRecords() async {
        guard !selectedVIN.isEmpty else { status = "请先选择车辆"; return }
        isBusy = true
        defer { isBusy = false }

        if brand == .zhiyun {
            guard let z = zhiyun else { status = "请先登录"; return }
            do {
                let value = try await z.tripRecords(vin: selectedVIN)
                tripJSON = value
                tripRecordsText = pretty(value)
                status = "行程记录已读取"
            } catch {
                tripRecordsText = "读取失败：" + describe(error)
                status = "读取行程失败：" + describe(error)
            }
            return
        }
        if brand == .jetour {
            status = "捷途暂不支持行程记录查询"
            tripRecordsText = "捷途暂不支持行程记录查询"
            return
        }

        guard let c = chery else { status = "请先登录"; return }
        let vin = selectedVIN
        var blocks: [String] = []
        var gotAny = false

        // 1) 完整行程列表（NTSP 老平台）
        do {
            let v = try await c.tripRecords(vin: vin)
            let txt = pretty(v)
            if !txt.isEmpty && txt != "{}" && txt != "[]" {
                blocks.append("【行程列表】\n" + txt); gotAny = true
            } else {
                blocks.append("【行程列表】服务器返回空")
            }
        } catch { blocks.append("【行程列表】" + describe(error)) }

        // 2) 最近一次行程（DTSP 等平台可用）
        lastTripJSON = nil
        do {
            let v = try await c.lastTrip(vin: vin)
            let txt = pretty(v)
            blocks.append("【最近一次行程】\n" + txt)
            if !txt.isEmpty && txt != "{}" && txt != "[]" {
                lastTripJSON = v; gotAny = true
            }
        } catch { blocks.append("【最近一次行程】" + describe(error)) }

        // 3) 最近一次行程详情（含 GPS 轨迹点）
        lastTripDetailJSON = nil
        do {
            let v = try await c.lastTripDetail(vin: vin)
            let txt = pretty(v)
            blocks.append("【行程详情】\n" + txt)
            if !txt.isEmpty && txt != "{}" && txt != "[]" {
                lastTripDetailJSON = v; gotAny = true
            }
        } catch { blocks.append("【行程详情】" + describe(error)) }

        // 4) 行程记录开关状态
        do {
            let v = try await c.tripRecordState(vin: vin)
            let txt = pretty(v)
            if !txt.isEmpty && txt != "{}" && txt != "[]" {
                blocks.append("【行程开关状态】\n" + txt); gotAny = true
            } else {
                blocks.append("【行程开关状态】服务器返回空")
            }
        } catch { blocks.append("【行程开关状态】" + describe(error)) }

        // 解析累计汇总（服务端返回的 distanceSum / consumeTimeSum）
        if let sum = lastTripJSON {
            func num(_ key: String) -> Double {
                let t = sum[key].text
                if let d = Double(t) { return d }
                if let r = t.range(of: #"[0-9]+(?:\.[0-9]+)?"#, options: .regularExpression),
                   let d = Double(t[r]) { return d }
                return 0
            }
            tripTotalDistance = num("distanceSum")
            tripTotalDurationText = sum["consumeTimeSum"].text
        }

        // 把最近一次行程并入本地 15 天历史（同一条去重）
        if let detail = lastTripDetailJSON, let last = lastTripJSON {
            let endTime = detail["endTime"].text          // "2026-12-19 16:56:15"
            let mileage = detail["mileage"].text.isEmpty ? last["distance"].text : detail["mileage"].text
            var dist = Double(mileage) ?? 0
            if dist == 0, let r = mileage.range(of: #"[0-9]+(?:\.[0-9]+)?"#, options: .regularExpression) {
                dist = Double(mileage[r]) ?? 0
            }
            // 时长：最近一次 consumeTime（如 "3分钟"）
            let durText = last["consumeTime"].text
            var durMin: Double = 0
            if let r = durText.range(of: #"[0-9]+(?:\.[0-9]+)?"#, options: .regularExpression),
               let n = Double(durText[r]) {
                durMin = durText.contains("小时") ? n * 60 : n
            }
            // 结束坐标
            var eLat: Double? = nil, eLon: Double? = nil
            if let arr = detail["points"].array, let p = arr.last {
                eLat = Double(p["lat"].text); eLon = Double(p["lon"].text)
            }
            // 从 endTime 取日期和时分
            let dayKey = String(endTime.prefix(10))
            let startTime = endTime.count >= 16 ? String(endTime.dropFirst(11).prefix(5)) : ""
            if !dayKey.isEmpty, dayKey.count == 10 {
                let entry = TripEntry(dayKey: dayKey, start: startTime, startTime: startTime,
                                      distanceKm: dist, durationMin: durMin, endLat: eLat, endLon: eLon)
                TripHistoryStore.shared.upsert(vin: vin, entry: entry)
            }
        }
        tripEntries = TripHistoryStore.shared.load(vin: vin)
        tripJSON = nil
        tripRecordsText = blocks.joined(separator: "\n\n")
        status = gotAny ? "行程数据已读取" : "四个行程接口均未取到数据（见详情）"
    }

    /// 加载本地已累积的行程（不触发网络）
    func loadCachedTrips() {
        guard !selectedVIN.isEmpty else { return }
        tripEntries = TripHistoryStore.shared.load(vin: selectedVIN)
    }

    // MARK: 实时天气
    func setWeatherCity(_ name: String, lat: Double, lon: Double) {
        weatherCity = name
        weatherLat = lat
        weatherLon = lon
        UserDefaults.standard.set(name, forKey: "weatherCity")
        UserDefaults.standard.set(lat, forKey: "weatherLat")
        UserDefaults.standard.set(lon, forKey: "weatherLon")
        Task { await loadWeather() }
    }

    func loadWeather() async {
        let lat = weatherLat, lon = weatherLon
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code&timezone=Asia%2FShanghai") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let cur = obj["current"] as? [String: Any] {
                if let t = cur["temperature_2m"] as? Double { weatherTemp = Int(t.rounded()) }
                else if let t = cur["temperature_2m"] as? NSNumber { weatherTemp = Int(t.doubleValue.rounded()) }
                else if let t = cur["temperature_2m"] as? Int { weatherTemp = t }
                if let c = cur["weather_code"] as? Int { weatherCode = c }
                else if let c = cur["weather_code"] as? NSNumber { weatherCode = c.intValue }
                weatherDesc = Self.weatherText(weatherCode)
                let fmt = DateFormatter(); fmt.dateFormat = "HH:mm"
                weatherUpdated = fmt.string(from: Date())
            }
        } catch {
            // 天气失败不影响主功能，保留上次值
            if weatherUpdated.isEmpty { weatherDesc = "天气暂不可用" }
        }
    }

    static func weatherText(_ code: Int) -> String {
        switch code {
        case 0: return "晴朗"
        case 1: return "少云"
        case 2: return "多云"
        case 3: return "阴天"
        case 45, 48: return "有雾"
        case 51...57: return "毛毛雨"
        case 61...67: return "下雨"
        case 71...77: return "下雪"
        case 80...82: return "阵雨"
        case 85, 86: return "阵雪"
        case 95, 96, 99: return "雷雨"
        default: return "多云"
        }
    }
    static func weatherIcon(_ code: Int) -> String {
        switch code {
        case 0, 1: return "sun.max.fill"
        case 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 80...82: return "cloud.sun.rain.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.sun.fill"
        }
    }

    /// 读取最近一次行程摘要
    func loadLastTrip() async {
        guard !selectedVIN.isEmpty else { status = "请先选择车辆"; return }
        isBusy = true
        defer { isBusy = false }
        do {
            guard let c = chery, brand == .chery || brand == .qq else {
                status = "当前品牌暂不支持最近行程摘要"; return
            }
            let value = try await c.lastTrip(vin: selectedVIN)
            lastTripText = pretty(value)
            status = "最近行程已读取"
        } catch {
            lastTripText = "读取失败：" + describe(error)
            status = "读取最近行程失败：" + describe(error)
        }
    }

    /// 刷新车辆位置：下发定位刷新指令后，读取最新车况里的经纬度
    func refreshLocation() async {
        guard !selectedVIN.isEmpty else { status = "请先选择车辆"; return }
        isBusy = true
        defer { isBusy = false }
        do {
            guard let c = chery, brand == .chery || brand == .qq else {
                status = "当前品牌暂不支持车辆定位"; return
            }
            // 先下发定位刷新，再读取车况中的位置字段
            _ = try await c.controls.vehicleLocation([:], vin: selectedVIN, allowUnverified: true)
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            let v = try await c.state(vin: selectedVIN)
            let latKeys = ["latitude", "lat", "gpsLatitude", "vehLatitude"]
            let lonKeys = ["longitude", "lon", "lng", "gpsLongitude", "vehLongitude"]
            var lat = "", lon = ""
            for k in latKeys { let t = v[k].text; if !t.isEmpty { lat = t; break } }
            for k in lonKeys { let t = v[k].text; if !t.isEmpty { lon = t; break } }
            if lat.isEmpty && lon.isEmpty {
                // 车况顶层没有坐标，展示完整车况里的定位相关原文
                locationText = "已下发定位刷新。服务器返回的定位字段：\n" + pretty(v)
            } else {
                locationText = "纬度：\(lat)\n经度：\(lon)\n地图：https://uri.amap.com/marker?position=\(lon),\(lat)"
            }
            status = "车辆定位已刷新"
        } catch {
            locationText = "刷新失败：" + describe(error)
            status = "刷新定位失败：" + describe(error)
        }
    }

    /// 读取车辆功能权限（哪些远程功能对本车可用）
    func loadPermissions() async {
        guard !selectedVIN.isEmpty else { status = "请先选择车辆"; return }
        isBusy = true
        defer { isBusy = false }
        do {
            guard let c = chery, brand == .chery || brand == .qq else {
                status = "当前品牌暂不支持权限查询"; return
            }
            let value = try await c.permissions(vin: selectedVIN)
            permissionJSON = value
            featuresText = pretty(value)
            status = "车辆权限已读取"
        } catch {
            featuresText = "读取失败：" + describe(error)
            status = "读取权限失败：" + describe(error)
        }
    }

    // MARK: 真实车况字段（供界面显示，读不到返回 nil）
    var realFuel: Double? { guard let s = stateJSON else { return nil }; return fuelPercent(s) }
    var realBattery: Double? { guard let s = stateJSON else { return nil }; return batteryPercent(s) }
    var realRange: Double? { guard let s = stateJSON else { return nil }; return rangeKm(s) }
    var realOdometer: Double? { guard let s = stateJSON else { return nil }; return odometerKm(s) }
    var hasState: Bool { stateJSON != nil }

    // MARK: 实时状态（读不到返回 nil，界面显示「—」，绝不编造）
    var realDoorLock: String? { stateJSON.flatMap { doorLockState($0) }.flatMap { Self.humanize($0, kind: .door) } }
    var realEngine: String? { stateJSON.flatMap { engineState($0) }.flatMap { Self.humanize($0, kind: .engine) } }
    var realWindow: String? { stateJSON.flatMap { windowState($0) }.flatMap { Self.humanize($0, kind: .window) } }
    var realCabinTemp: Double? { stateJSON.flatMap { cabinTemp($0) } }
    var realLatLon: (Double, Double)? { stateJSON.flatMap { vehicleLatLon($0) } }

    private enum StateKind { case door, engine, window }
    private static func humanize(_ raw: String, kind: StateKind) -> String {
        let s = raw.lowercased()
        switch kind {
        case .door:
            if s.contains("unlock") || s == "0" || s == "false" || s.contains("open") { return "已解锁" }
            if s.contains("lock") || s == "1" || s == "true" || s.contains("close") { return "已上锁" }
        case .engine:
            if s.contains("stop") || s == "0" || s == "false" || s.contains("off") || s.contains("flameout") { return "熄火" }
            if s.contains("start") || s == "1" || s == "true" || s.contains("run") || s.contains("on") { return "运转中" }
        case .window:
            if s.contains("close") || s == "0" || s == "false" { return "已关闭" }
            if s.contains("open") || s == "1" || s == "true" || s.contains("vent") { return "已打开" }
        }
        // 已经是中文或无法归类，原样展示
        return raw
    }

    // MARK: 下发控制
    func perform(_ cmd: VehicleCommand) async {
        guard !selectedVIN.isEmpty else { status = "请先选择车辆"; return }
        guard !isBusy else {
            status = "上一条指令还在执行，请稍候再点"
            lastResult = "指令被忽略：" + status
            return
        }
        isBusy = true
        defer { isBusy = false }
        lastResult = "正在下发「\(cmd.rawValue)」…"
        let vin = selectedVIN
        do {
            switch brand {
            case .chery:
                guard let c = chery else { status = "请先登录"; return }
                let ticket: CommandTicket
                switch cmd {
                case .lock: ticket = try await c.lock(vin: vin)
                case .unlock: ticket = try await c.unlock(vin: vin, allowUnverified: true)
                case .findCar: ticket = try await c.controls.findCar(vin: vin, allowUnverified: true)
                case .windowOpen: ticket = try await c.controlWindows(mode: "open", vin: vin)
                case .windowClose: ticket = try await c.controlWindows(mode: "close", vin: vin)
                case .windowVent: ticket = try await c.controlWindows(mode: "vent", vin: vin)
                case .sunroofOpen: ticket = try await c.controls.sunroof([
                    "skylightType": .string("1"), "controlType": .string("1")
                ], vin: vin, allowUnverified: true)
                case .sunroofClose: ticket = try await c.controls.sunroof([
                    "skylightType": .string("1"), "controlType": .string("0")
                ], vin: vin, allowUnverified: true)
                case .tailgate: ticket = try await c.controlTailgate(mode: "open", vin: vin, allowUnverified: true)
                case .tailgateClose: ticket = try await c.controlTailgate(mode: "close", vin: vin, allowUnverified: true)
                case .frunk: ticket = try await c.controls.frunkControl(["controlType": .number(1)], vin: vin, allowUnverified: true)
                case .airOn:
                    ticket = try await c.controls.air([
                        "airControlType": .string("1"), "temperature": .string("25"),
                        "times": .string("5"), "airType": .string("0"),
                    ], vin: vin, allowUnverified: true)
                case .airOff:
                    ticket = try await c.controls.air([
                        "airControlType": .string("0"), "airType": .string("0"),
                    ], vin: vin, allowUnverified: true)
                case .seatHeat:
                    ticket = try await c.controls.seat(["mSeatHeating": .string("1"), "pSeatHeating": .string("1"), "times": .number(5)], vin: vin, allowUnverified: true)
                case .seatVent:
                    ticket = try await c.controls.seat(["mSeatAiry": .string("1"), "pSeatAiry": .string("1"), "times": .number(5)], vin: vin, allowUnverified: true)
                case .frontDefrost:
                    ticket = try await c.controls.frontWindshield(["frontWindshieldHeat": .string("1"), "times": .number(5)], vin: vin, allowUnverified: true)
                case .rearDefrost:
                    ticket = try await c.controls.rearWindowDefrosting(["controlType": .number(1), "times": .number(5)], vin: vin, allowUnverified: true)
                case .rapidHeat:
                    ticket = try await c.controls.air(["rapidHeat": .string("1"), "times": .string("5"), "airType": .string("0")], vin: vin, allowUnverified: true)
                case .rapidCold:
                    ticket = try await c.controls.air(["rapidCold": .string("1"), "times": .string("5"), "airType": .string("0")], vin: vin, allowUnverified: true)
                case .start: ticket = try await c.startEngine(minutes: 15, vin: vin)
                case .stop: ticket = try await c.stopEngine(vin: vin, allowUnverified: true)
                case .reserve: ticket = try await c.controls.vehicleStandby(["prepareCarSwitch": .string("1")], vin: vin, allowUnverified: true)
                case .chargeStart: ticket = try await c.controls.chargeStartStopControl(["controlType": .string("1")], vin: vin, allowUnverified: true)
                case .chargeStop: ticket = try await c.controls.chargeStartStopControl(["controlType": .string("0")], vin: vin, allowUnverified: true)
                case .batteryHeat: ticket = try await c.controls.batteryPackHeat(["switchState": .string("1")], vin: vin, allowUnverified: true)
                case .eagleEye: ticket = try await c.controls.eagleEyeFindCar([:], vin: vin, allowUnverified: true)
                case .welcomeLight:
                    ticket = try await c.controls.welcomeLightControl(["controlType": .string("1"), "mode": .string("1")], vin: vin, allowUnverified: true)
                case .lowBeam: ticket = try await c.controls.lowBeamControl(["controlType": .number(1)], vin: vin, allowUnverified: true)
                case .steeringHeat: ticket = try await c.controls.steeringWheelControl(["controlType": .string("1"), "level": .number(1), "times": .number(5)], vin: vin, allowUnverified: true)
                case .sunShade: ticket = try await c.controls.sunShadeControl(["controlType": .number(1)], vin: vin, allowUnverified: true)
                case .sentinel: ticket = try await c.controls.sentinelMode(["controlType": .number(1)], vin: vin, allowUnverified: true)
                case .petMode: ticket = try await c.controls.petMode(["controlType": .number(1), "temperature": .string("24")], vin: vin, allowUnverified: true)
                case .theftRemind: ticket = try await c.controls.theftRemind(["theftAlarmSwitch": .string("1")], vin: vin, allowUnverified: true)
                case .wakeup: ticket = try await c.controls.vehicleUdpAwaken([:], vin: vin, allowUnverified: true)
                case .locate: ticket = try await c.controls.vehicleLocation([:], vin: vin, allowUnverified: true)
                case .vehicleInspection: ticket = try await c.controls.vehicleInspection([:], vin: vin, allowUnverified: true)
                }
                let r = try await c.waitForCommand(ticket)
                lastResult = "状态：\(r.status)　结果码：\(r.resultCode)　\(r.message)"

            case .zhiyun:
                guard let z = zhiyun else { status = "请先登录"; return }
                let zc: ZhiyunCommand?
                switch cmd {
                case .lock: zc = .lock
                case .unlock: zc = .unlock
                case .findCar: zc = .findCar
                case .windowOpen: zc = .windowOpen
                case .windowClose: zc = .windowClose
                case .airOn: zc = .airOn(temperature: 25, minutes: 5, airType: 1)
                case .airOff: zc = .airOff(airType: 1)
                case .start: zc = .engineStart(minutes: 5)
                case .stop: zc = .engineStop
                case .tailgate: zc = .trunkUnlock
                default: zc = nil
                }
                guard let command = zc else { status = "智云暂不支持「\(cmd.rawValue)」"; lastResult = "智云不支持此指令"; return }
                let credential: ZhiyunCredential = pin.isEmpty ? .nativePasswordless : .numericPIN(pin)
                let ticket = try await z.submit(command, vin: vin, credential: credential)
                let r = try await z.waitForReceipt(ticket)
                lastResult = "状态：\(r.status.rawValue)　结果：\(r.result)　\(r.message)"

            case .jetour:
                guard let s = jetourStsp else { status = "请先登录"; return }
                let action: String
                var params: [String: JSON] = [:]
                switch cmd {
                case .lock: action = "lock"; params = ["lockType": .string("0")]
                case .unlock: action = "unlock"; params = ["lockType": .string("1")]
                case .findCar: action = "find_car"; params = ["controlType": .number(1)]
                case .windowOpen: action = "window_open"
                case .windowClose: action = "window_close"
                case .airOn:
                    action = "air"
                    params = ["airControlType": .string("1"), "temperature": .string("25"),
                              "times": .string("5"), "airType": .string("0")]
                case .airOff: action = "air"; params = ["airControlType": .string("0"), "airType": .string("0")]
                case .start: action = "engine_start"
                case .stop: action = "engine_stop"
                case .tailgate: action = "tailgate"; params = ["controlType": .string("1")]
                default: status = "捷途暂不支持「\(cmd.rawValue)」"; lastResult = "捷途不支持此指令"; return
                }
                let ticket = try await s.submitControl(vin: vin, action: action,
                                                       parameters: params, modelCode: modelCode)
                let r = try await s.waitForCommand(ticket)
                lastResult = "状态：\(r.status)　结果码：\(r.resultCode)　\(r.message)"

            case .qq:
                guard let c = chery else { status = "请先登录"; return }
                let action: String
                switch cmd {
                case .lock: action = "lock"
                case .unlock: action = "unlock"
                case .windowOpen: action = "window_open"
                case .windowClose: action = "window_close"
                case .airOn: action = "air_on"
                case .airOff: action = "air_off"
                default: status = "QQ 暂不支持「\(cmd.rawValue)」"; lastResult = "QQ 不支持此指令"; return
                }
                let ticket = try await c.qqControl(vin: vin, action: action)
                let r = try await c.waitForCommand(ticket)
                lastResult = "状态：\(r.status)　结果码：\(r.resultCode)　\(r.message)"
            }
            status = "指令已提交并查询回执"
        } catch {
            let reason = describe(error)
            status = "控制失败：" + reason
            lastResult = "「\(cmd.rawValue)」控制失败：\(reason)"
        }
    }

    /// 设置奇瑞车控密码（服务器要求 x-Rc-Pwd，未设置会被拒 400）
    func setControlPassword(_ value: String) async {
        guard !value.isEmpty else { status = "请输入车控密码"; return }
        do {
            if brand == .chery || brand == .qq {
                let c = try ensureChery()
                try await c.setControlCredential(value)
            } else {
                // 智云 / 捷途用 PIN，直接保存在 store
                pin = value
            }
            controlPassword = value
            UserDefaults.standard.set(value, forKey: "controlPassword")
            status = "车控密码已保存，请重新下发指令"
        } catch {
            status = "保存车控密码失败：" + describe(error)
        }
    }

    // MARK: 退出
    func logout() {
        chery = nil
        zhiyun = nil
        jetourAccount = nil
        jetourStsp = nil
        loggedIn = false
        vehicleRows = []
        selectedVIN = ""
        stateText = "尚未读取车况"
        stateJSON = nil
        stateError = ""
        lastResult = "尚无指令回执"
        qqImageBase64 = ""
        status = "已退出登录"
    }
}
