import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var store = VehicleStore()

    var body: some View {
        NavigationView {
            Form {
                if store.loggedIn {
                    loggedInSection
                } else {
                    loginSection
                }
            }
            .navigationTitle("车控助手")
            .navigationBarItems(trailing: store.loggedIn ? Button("退出") { store.logout() } : nil)
        }
        .sheet(isPresented: $store.showSlider) {
            SliderSheetView()
                .environmentObject(store)
        }
    }

    // MARK: - 登录区
    private var loginSection: some View {
        Group {
            Section(header: Text("第一步：选择品牌")) {
                Picker("品牌", selection: $store.brand) {
                    ForEach(Brand.allCases) { Text($0.rawValue).tag($0) }
                }
            }

            Section(header: Text("第二步：登录方式")) {
                if store.brand == .chery || store.brand == .jetour {
                    Picker("方式", selection: $store.usePassword) {
                        Text("密码登录").tag(true)
                        Text("短信登录").tag(false)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }

                TextField("手机号（11 位）", text: $store.phone)
                    .keyboardType(.numberPad)
                    .autocapitalization(.none)

                if (store.brand == .chery || store.brand == .jetour) && store.usePassword {
                    SecureField("密码", text: $store.password)
                }

                if needsSMS {
                    TextField("短信验证码", text: $store.smsCode)
                        .keyboardType(.numberPad)
                    Button {
                        Task { await store.requestCode() }
                    } label: {
                        Label("获取短信验证码", systemImage: "message")
                    }
                }
            }

            // 品牌专属字段
            Section(header: Text("品牌补充信息")) {
                switch store.brand {
                case .qq:
                    if let data = Data(base64Encoded: store.qqImageBase64), let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit().frame(height: 110)
                    }
                    TextField("图形验证码（上面图片）", text: $store.imageCode)
                        .autocapitalization(.none)
                    Button {
                        Task { await store.sendQQSMS() }
                    } label: {
                        Label("确认图形码并发短信", systemImage: "arrow.right")
                    }
                case .zhiyun:
                    TextField("设备验证码（如需设备验证）", text: $store.deviceCode)
                        .keyboardType(.numberPad)
                    Button {
                        Task { await store.verifyZhiyunDevice() }
                    } label: {
                        Label("设备验证", systemImage: "iphone")
                    }
                    TextField("车控 PIN（可留空，留空用免密）", text: $store.pin)
                case .jetour:
                    TextField("车型代码 modelCode（默认 KX65EV）", text: $store.modelCode)
                        .autocapitalization(.none)
                case .chery:
                    Text("奇瑞可用密码登录，或短信登录。")
                        .font(.footnote).foregroundColor(.secondary)
                }
            }

            Section {
                Button {
                    Task { await store.login() }
                } label: {
                    HStack {
                        if store.isBusy { ProgressView() }
                        Text("登录").bold()
                    }
                }
                .disabled(store.isBusy)

                Text(store.status)
                    .font(.footnote).foregroundColor(.secondary)
            }

            Section(header: Text("说明")) {
                Text("本应用调用开源 chery-cloud-sdk，为非官方协议，功能未经实车验证。请仅在你自己的车辆上使用，注意账号安全。")
                    .font(.footnote).foregroundColor(.secondary)
            }
        }
    }

    private var needsSMS: Bool {
        if store.brand == .qq || store.brand == .zhiyun { return true }
        return !store.usePassword
    }

    // MARK: - 登录后的区
    private var loggedInSection: some View {
        Group {
            Section(header: Text("车辆")) {
                Picker("选择车辆", selection: $store.selectedVIN) {
                    ForEach(store.vehicleRows) { car in
                        Text(car.label).tag(car.vin)
                    }
                }
                Button {
                    Task { await store.loadVehicles() }
                } label: {
                    Label("刷新车辆列表", systemImage: "arrow.clockwise")
                }
                Button {
                    Task { await store.loadState() }
                } label: {
                    Label("刷新车况", systemImage: "satellitedish")
                }
            }

            Section(header: Text("常用控制（点按即下发，请确认车辆周围安全）")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92))], spacing: 12) {
                    ForEach(VehicleCommand.allCases) { cmd in
                        Button {
                            Task { await store.perform(cmd) }
                        } label: {
                            Text(cmd.rawValue).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(store.isBusy || store.selectedVIN.isEmpty)
                    }
                }
                .padding(.vertical, 4)
            }

            Section(header: Text("指令回执")) {
                Text(store.lastResult).font(.footnote)
                Text(store.status).font(.footnote).foregroundColor(.secondary)
            }

            Section(header: Text("车况原始数据")) {
                ScrollView {
                    Text(store.stateText)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                }
                .frame(height: 240)
            }
        }
    }
}

// MARK: - 奇瑞滑块验证弹层
struct SliderSheetView: View {
    @EnvironmentObject var store: VehicleStore

    var body: some View {
        NavigationView {
            ZStack {
                if let url = store.sliderSourceURL {
                    SliderWebView(
                        html: store.sliderHTML,
                        sourceURL: url,
                        bootstrap: store.sliderBootstrap
                    ) { message in
                        Task { await store.handleSliderMessage(message) }
                    }
                }
            }
            .navigationTitle("安全验证")
            .navigationBarItems(leading: Button("取消") {
                store.cancelSlider()
            })
        }
        .navigationViewStyle(.stack)
    }
}
