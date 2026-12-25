import Foundation
import CheryVehicleSDK

func describe(_ error: Error) -> String {
    switch error {
    case let e as CheryError:
        switch e {
        case .invalidInput: return "参数无效（请确认已选择车辆）"
        case .authentication: return "登录已失效，请退出后重新登录"
        case .protocolError: return "服务器返回异常，请重试"
        case .transport: return "网络连接失败，请检查网络"
        case .http(let code): return "网络错误 HTTP \(code)"
        case .business(let code):
            if code == "400" { return "服务器拒绝(400)：多为车控密码未设置或车辆离线" }
            return "服务器拒绝(\(code))：请核对车辆是否在线、车控密码是否正确"
        case .unsupported: return "该功能不支持当前品牌或车型"
        case .busy: return "上一条指令还在执行，请稍候再点"
        case .uncertain: return "指令结果不确定，请先看车辆实际状态，勿重复下发"
        case .timeout: return "等待车辆回执超时：车辆可能离线或未响应，指令可能未执行"
        }
    case let e as QQLoginError: return e.description
    case let e as JetourNTSPError: return e.description
    case let e as STSPError: return "服务错误 \(e.code)：\(e.serverMessage)"
    case let e as DTSPParameterError: return e.localizedDescription
    case let e as DTSPWakeupError: return e.localizedDescription
    case let e as SliderVerificationError:
        switch e {
        case .invalidInput: return "滑块验证参数无效"
        case .invalidState: return "滑块验证状态错误，请重试"
        case .untrustedSource: return "滑块验证来源不受信任"
        case .failed: return "滑块验证未通过，请重试"
        }
    case let e as ZhiyunError:
        switch e {
        case .service(let code, let msg): return "服务错误 \(code)：\(msg)"
        case .uncertain: return "指令状态不确定，请勿重复下发，先核对车辆实际状态"
        case .unresolved: return "存在未确认的指令"
        case .deadline: return "查询回执超时，稍后可再查"
        }
    default: return "\(error)"
    }
}

// 验证码 / 滑块场景专用错误描述（避免把控车密码文案套到短信上）
func describeSMS(_ error: Error) -> String {
    if let e = error as? CheryError {
        switch e {
        case .invalidInput: return "手机号格式不正确"
        case .authentication: return "登录已失效，请重新获取验证码"
        case .protocolError: return "服务器返回异常，请稍后重试"
        case .transport: return "网络连接失败，请检查网络"
        case .http(let code): return "网络错误 HTTP \(code)"
        case .business(let code):
            if code == "500" { return "服务器繁忙，短信通道暂时不可用，请间隔几分钟后重试" }
            if code == "400" { return "短信请求被拒绝，请稍后重试" }
            return "服务器拒绝(\(code))，请稍后重试"
        case .timeout: return "请求超时，请检查网络后重试"
        case .busy: return "操作太快，请稍候再点"
        default: return describe(error)
        }
    }
    return describe(error)
}

// 从 SDK 的 JSON 里取 VIN（不同平台字段名不同）
func vin(of car: JSON) -> String {
    let v = car["vin"].text
    if !v.isEmpty { return v }
    return car["vinCode"].text
}

// 生成车辆展示文字
func vehicleLabel(_ car: JSON) -> String {
    let candidates = ["nickName", "vehicleName", "seriesName", "modelName", "vehicleModel", "carModel", "plateNum"]
    var name = ""
    for key in candidates {
        let s = car[key].text
        if !s.isEmpty { name = s; break }
    }
    let v = vin(of: car)
    if name.isEmpty { return v.isEmpty ? "未命名车辆" : v }
    return v.isEmpty ? name : "\(name) · \(v)"
}

// 从 SDK 的 JSON 里按多个候选键取数字（支持 number / string，过滤哨兵值）
func pickNum(_ state: JSON, keys: [String]) -> Double? {
    for key in keys {
        let v = state[key]
        let num: Double?
        switch v {
        case .number(let n): num = n
        case .string(let s):
            num = Double(s.trimmingCharacters(in: .whitespacesAndNewlines))
        default: continue
        }
        if let n = num, n.isFinite, n >= 0, ![65535, 4294967295, 281474976710655].contains(n) {
            return n
        }
    }
    return nil
}

// 车况：油量/电量百分比、续航、总里程（不同平台字段不同，多候选兜底）
func fuelPercent(_ state: JSON) -> Double? {
    if let v = pickNum(state, keys: ["fuelLevel", "oilSurplus", "fuelPercent", "fuel_percent", "oilPercent", "gasLevel"]) { return v }
    return pickNum(state, keys: ["electricitySurplus", "soc", "batteryPercent"])
}
func batteryPercent(_ state: JSON) -> Double? {
    pickNum(state, keys: ["electricitySurplus", "soc", "batteryPercent", "electricityLeft"])
}
func rangeKm(_ state: JSON) -> Double? {
    pickNum(state, keys: ["mileageSurplus", "electricitymileage", "electricEnduranceMileage", "enduranceMileage", "remainingRange", "range", "drivingRange"])
}
func odometerKm(_ state: JSON) -> Double? {
    pickNum(state, keys: ["mileage", "odometer", "drivMileage", "totalMileage", "mileageTotal", "accumulatedMileage"])
}

// JSON 单值转数字（兼容字符串带单位）
func jsonNum(_ v: JSON) -> Double? {
    switch v {
    case .number(let n): return n.isFinite ? n : nil
    case .string(let s):
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if let d = Double(t) { return d }
        if let r = t.range(of: #"[0-9]+(?:\.[0-9]+)?"#, options: .regularExpression),
           let d = Double(t[r]) { return d }
        return nil
    default: return nil
    }
}

// 胎压：兼容 kPa(250→2.5bar)、bar(2.5)、字符串带单位("250 kPa")
func tyreBar(_ state: JSON, keys: [String]) -> Double? {
    for k in keys {
        guard let n = jsonNum(state[k]), n >= 0,
              ![65535, 4294967295, 281474976710655].contains(n) else { continue }
        return n > 10 ? n / 100 : n
    }
    return nil
}

// 深度扫描车况所有层级的胎压字段（不同车型固件字段名可能不同）
func deepTyreBar(_ state: JSON, hints: [String]) -> Double? {
    func matched(_ key: String) -> Bool {
        let l = key.lowercased()
        let pos = hints.contains { h in l.contains(h.lowercased()) }
        let press = l.contains("tyre") || l.contains("tire") || l.contains("pressure")
        let exclude = l.contains("temp") || l.contains("call") || l.contains("alarm")
                   || l.contains("warn") || l.contains("low") || l.contains("unit")
        return pos && press && !exclude
    }
    func walk(_ j: JSON) -> Double? {
        switch j {
        case .object(let o):
            for (k, v) in o where matched(k) {
                if let n = jsonNum(v), n > 0, n < 1000,
                   ![65535, 4294967295, 281474976710655].contains(n) {
                    return n > 10 ? n / 100 : n
                }
            }
            for (_, v) in o { if let f = walk(v) { return f } }
        case .array(let a):
            for v in a { if let f = walk(v) { return f } }
        default: break
        }
        return nil
    }
    return walk(state)
}

// MARK: - 实时状态解析（多候选键 + 深度扫描，读不到返回 nil，界面显示「—」，绝不编造）

/// 递归遍历 JSON，按条件找第一个匹配字段
func findJSONValue(_ j: JSON, match: (String, JSON) -> Bool) -> JSON? {
    switch j {
    case .object(let o):
        for (k, v) in o where match(k, v) { return v }
        for (_, v) in o { if let f = findJSONValue(v, match: match) { return f } }
    case .array(let a):
        for v in a { if let f = findJSONValue(v, match: match) { return f } }
    default: break
    }
    return nil
}

/// 数值型状态：0/1 或枚举文本 → 中文状态
private func stateText(_ v: JSON) -> String? {
    switch v {
    case .string(let s):
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    case .number(let n):
        return "\(Int(n.rounded()))"
    case .bool(let b): return b ? "是" : "否"
    default: return nil
    }
}

/// 车门与锁状态
func doorLockState(_ state: JSON) -> String? {
    let keys = ["doorLockState", "lockState", "centralLockState", "doorState", "lockStatus", "centralLock"]
    for k in keys {
        if let t = stateText(state[k]) { return t }
    }
    if let v = findJSONValue(state, match: { k, _ in
        let l = k.lowercased()
        return (l.contains("doorlock") || l.contains("lockstate") || l.contains("centrallock")) && !l.contains("time")
    }), let t = stateText(v) { return t }
    return nil
}

/// 发动机状态
func engineState(_ state: JSON) -> String? {
    let keys = ["engineState", "engineStatus", "engineOn", "engineStartState", "vehiclePowerState", "powerState"]
    for k in keys {
        if let t = stateText(state[k]) { return t }
    }
    if let v = findJSONValue(state, match: { k, _ in
        let l = k.lowercased()
        return (l.contains("enginestate") || l.contains("enginestatus") || l == "engineon") && !l.contains("time")
    }), let t = stateText(v) { return t }
    return nil
}

/// 车窗状态
func windowState(_ state: JSON) -> String? {
    let keys = ["windowState", "windowStatus", "windowOpenState", "fourWindowState", "carWindowState"]
    for k in keys {
        if let t = stateText(state[k]) { return t }
    }
    if let v = findJSONValue(state, match: { k, _ in
        let l = k.lowercased()
        return (l.contains("windowstate") || l.contains("windowstatus")) && !l.contains("time")
    }), let t = stateText(v) { return t }
    return nil
}

/// 车内温度
func cabinTemp(_ state: JSON) -> Double? {
    let keys = ["interiorTemp", "cabinTemp", "inCarTemp", "insideTemp", "carInnerTemp", "interiorTemperature", "roomTemp", "airInnerTemp"]
    for k in keys {
        if let n = jsonNum(state[k]), n > -50, n < 100 { return n }
    }
    if let v = findJSONValue(state, match: { k, _ in
        let l = k.lowercased()
        return (l.contains("interior") || l.contains("cabin") || l.contains("incar") || l.contains("inside") || l.contains("inner")) && l.contains("temp")
    }), let n = jsonNum(v), n > -50, n < 100 { return n }
    return nil
}

/// 车辆经纬度（来自车况定位字段）
func vehicleLatLon(_ state: JSON) -> (Double, Double)? {
    let latKeys = ["latitude", "lat", "gpsLatitude", "vehLatitude", "locationLat"]
    let lonKeys = ["longitude", "lon", "lng", "gpsLongitude", "vehLongitude", "locationLon"]
    var lat: Double? = nil, lon: Double? = nil
    for k in latKeys { if let n = jsonNum(state[k]), (-90...90).contains(n) { lat = n; break } }
    for k in lonKeys { if let n = jsonNum(state[k]), (-180...180).contains(n) { lon = n; break } }
    if lat == nil || lon == nil {
        if let v = findJSONValue(state, match: { k, _ in k.lowercased().contains("lat") && !k.lowercased().contains("late") }),
           let n = jsonNum(v), (-90...90).contains(n) { lat = n }
        if let v = findJSONValue(state, match: { k, _ in
            let l = k.lowercased(); return l.contains("lon") || l.contains("lng")
        }), let n = jsonNum(v), (-180...180).contains(n) { lon = n }
    }
    if let la = lat, let lo = lon { return (la, lo) }
    return nil
}

// 把 SDK 的 JSON 转成可读字符串
func pretty(_ value: JSON) -> String {
    func toAny(_ j: JSON) -> Any {
        switch j {
        case .object(let o): return o.mapValues { toAny($0) }
        case .array(let a): return a.map { toAny($0) }
        case .string(let s): return s
        case .number(let n): return n
        case .bool(let b): return b
        case .null: return NSNull()
        }
    }
    let obj = toAny(value)
    guard let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
          let text = String(data: data, encoding: .utf8) else {
        return (try? value.compact()) ?? "{}"
    }
    return text
}
