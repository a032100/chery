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

// 短信/滑块场景专用错误描述（与车控场景区分，避免误导）
func describeSMS(_ error: Error) -> String {
    switch error {
    case let e as CheryError:
        switch e {
        case .invalidInput: return "手机号或验证参数无效"
        case .authentication: return "会话已失效，请稍后重试"
        case .protocolError: return "服务器返回异常，请重试"
        case .transport: return "网络连接失败，请检查网络"
        case .http(let code): return "网络错误 HTTP \(code)"
        case .business(let code):
            if code == "500" { return "服务器繁忙(500)：验证票据未被接受或短信通道暂时不可用，请重试或稍后再发" }
            if code == "400" { return "请求被拒(400)：请确认手机号正确并重新完成安全验证" }
            return "服务器拒绝(\(code))，请稍后重试"
        case .busy: return "操作过于频繁，请稍候再试"
        case .timeout: return "请求超时，请检查网络后重试"
        case .unsupported, .uncertain: return "暂时无法发送，请重试"
        }
    case let e as SliderVerificationError:
        switch e {
        case .invalidInput: return "滑块参数无效，请重试"
        case .invalidState: return "验证已过期或重复，请重新获取验证码"
        case .untrustedSource: return "验证来源异常，请重试"
        case .failed: return "安全验证未通过，请重试"
        }
    default: return "\(error)"
    }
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

// 胎压：部分平台返回 250 表示 2.5bar，归一到 bar
func tyreBar(_ state: JSON, keys: [String]) -> Double? {
    guard let v = pickNum(state, keys: keys) else { return nil }
    return v > 10 ? v / 100 : v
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
