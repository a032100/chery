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

// MARK: - 常用指令
enum VehicleCommand: String, CaseIterable, Identifiable {
    case lock = "锁车"
    case unlock = "解锁"
    case findCar = "闪灯鸣笛"
    case windowOpen = "开窗"
    case windowClose = "关窗"
    case airOn = "开空调"
    case airOff = "关空调"
    case start = "远程启动"
    case stop = "熄火"
    case tailgate = "开后备箱"
    var id: String { rawValue }
}

// MARK: - 车辆行
struct VehicleRow: Identifiable, Hashable {
    let vin: String
    let label: String
    var id: String { vin }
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
    var sliderSession: SliderSession?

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
        // 直接用奇瑞官方验证页（.official），其生成的 ticket 才是服务端认可的，
        // 避免自建轻量页因腾讯滑块 AppId 不匹配导致票据校验失败(500)。
        sliderSession = try SliderSession(phone: phone)
        showSlider = true
    }

    /// 官方滑块验证完成回调：票据已由 SDK 校验通过，取出并发送短信
    func completeSlider(_ session: SliderSession) async {
        do {
            let proof = try session.consume(phone: phone)
            let c = try ensureChery()
            _ = try await c.sendSMSCode(phone: phone, slideVerifyParam: proof)
            showSlider = false
            sliderSession = nil
            status = "短信验证码已发送，请填写后点登录"
        } catch {
            showSlider = false
            sliderSession = nil
            status = "发送短信失败：" + describeSMS(error)
        }
    }

    /// 官方滑块验证失败回调
    func failSlider(_ error: Error) {
        showSlider = false
        sliderSession = nil
        status = "安全验证失败：" + describeSMS(error)
    }

    /// 官方验证页回传消息：校验票据；通过后立即发短信
    func handleOfficialSliderMessage(_ message: String) async {
        guard let s = sliderSession,
              let url = URL(string: s.descriptor()["url"].text) else { return }
        do {
            let result = try s.acceptMessage(message, sourceURL: url)
            if result == "verified" {
                await completeSlider(s)
            } else if result == "cancelled" {
                cancelSlider()
                status = "已取消安全验证"
            }
        } catch {
            failSlider(error)
        }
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
            status = "滑块/短信失败：" + describe(error)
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

    // MARK: 真实车况字段（供界面显示，读不到返回 nil）
    var realFuel: Double? { guard let s = stateJSON else { return nil }; return fuelPercent(s) }
    var realBattery: Double? { guard let s = stateJSON else { return nil }; return batteryPercent(s) }
    var realRange: Double? { guard let s = stateJSON else { return nil }; return rangeKm(s) }
    var realOdometer: Double? { guard let s = stateJSON else { return nil }; return odometerKm(s) }
    var hasState: Bool { stateJSON != nil }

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
                case .airOn:
                    ticket = try await c.controls.air([
                        "airControlType": .string("1"), "temperature": .string("25"),
                        "times": .string("5"), "airType": .string("0"),
                    ], vin: vin, allowUnverified: true)
                case .airOff:
                    ticket = try await c.controls.air([
                        "airControlType": .string("0"), "airType": .string("0"),
                    ], vin: vin, allowUnverified: true)
                case .start: ticket = try await c.startEngine(minutes: 15, vin: vin)
                case .stop: ticket = try await c.stopEngine(vin: vin, allowUnverified: true)
                case .tailgate:
                    ticket = try await c.controlTailgate(mode: "open", vin: vin, allowUnverified: true)
                }
                let r = try await c.waitForCommand(ticket)
                lastResult = "状态：\(r.status)　结果码：\(r.resultCode)　\(r.message)"

            case .zhiyun:
                guard let z = zhiyun else { status = "请先登录"; return }
                let zc: ZhiyunCommand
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
                }
                let credential: ZhiyunCredential = pin.isEmpty ? .nativePasswordless : .numericPIN(pin)
                let ticket = try await z.submit(zc, vin: vin, credential: credential)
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
                default: status = "QQ 暂不支持该指令"; return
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
