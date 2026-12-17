import Foundation
import CheryVehicleSDK

func describe(_ error: Error) -> String {
    switch error {
    case let e as CheryError: return e.description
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
