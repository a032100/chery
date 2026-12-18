import SwiftUI
import UIKit

// MARK: - 启动页
struct SplashView: View {
    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(hex: "1b3a6b"), Color(hex: "0d1d3a"), Color(hex: "070f22")],
                           center: .init(x: 0.5, y: 0.42), startRadius: 10, endRadius: 480)
                .ignoresSafeArea()
            RadialGradient(colors: [Color(hex: "4096ff").opacity(0.35), Color.clear],
                           center: .center, startRadius: 10, endRadius: 130)
                .frame(width: 200, height: 200)
            VStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 26)
                        .fill(LinearGradient(colors: [Color(hex: "12233f"), Color(hex: "0a1528")], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 92, height: 92)
                        .shadow(color: .black.opacity(0.5), radius: 14, x: 0, y: 8)
                    VStack(spacing: 6) {
                        Image(systemName: "car.fill").font(.system(size: 34, weight: .semibold)).foregroundColor(Color(hex: "5aa2ff"))
                        Rectangle().fill(Color(hex: "3d7fe0")).frame(width: 34, height: 2).cornerRadius(1)
                    }
                }
                Text("简车").font(.system(size: 23, weight: .heavy)).foregroundColor(.white)
                    .padding(.top, 22)
                Text("SIMPLE CAR").font(.system(size: 12, weight: .medium)).foregroundColor(Color(hex: "8fa6c8"))
                    .kerning(3).padding(.top, 7)
            }
        }
    }
}

// MARK: - 登录页
struct LoginView: View {
    @EnvironmentObject var store: VehicleStore
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    var body: some View {
        ZStack {
            p.homeBg.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // 头部
                    VStack(spacing: 8) {
                        Image(systemName: "car.fill")
                            .font(.system(size: 40)).foregroundColor(p.accent)
                            .frame(width: 74, height: 74).background(p.accent.opacity(0.12)).cornerRadius(20)
                        Text("简车 · 车控助手").font(.system(size: 22, weight: .heavy))
                        Text("非官方 chery-cloud-sdk · 支持奇瑞 / 智云 / 捷途 / QQ")
                            .font(.system(size: 11)).foregroundColor(p.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 24)

                    // 品牌选择
                    VStack(alignment: .leading, spacing: 10) {
                        sectionTitle("1", "选择品牌")
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(Brand.allCases) { b in
                                Button { withAnimation { store.brand = b } } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: store.brand == b ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(store.brand == b ? p.accent : p.textSecondary)
                                        Text(b.rawValue).font(.system(size: 13, weight: .semibold))
                                    }
                                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                                    .background(store.brand == b ? p.accent.opacity(0.10) : Color.clear)
                                    .cornerRadius(12)
                                    .overlay(RoundedRectangle(cornerRadius: 12)
                                        .stroke(store.brand == b ? p.accent : p.divider, lineWidth: store.brand == b ? 1.5 : 1))
                                    .foregroundColor(p.text)
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16).background(p.card).cornerRadius(16)
                    .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)

                    // 登录信息
                    VStack(alignment: .leading, spacing: 12) {
                        sectionTitle("2", "登录信息")
                        if store.brand == .chery || store.brand == .jetour {
                            Picker("登录方式", selection: $store.usePassword) {
                                Text("密码登录").tag(true)
                                Text("短信登录").tag(false)
                            }.pickerStyle(.segmented)
                        }
                        field("手机号（11 位）", text: $store.phone, keyboard: .numberPad)
                        if (store.brand == .chery || store.brand == .jetour) && store.usePassword {
                            SecureField("密码", text: $store.password)
                                .textFieldStyle(.roundedBorder)
                        }
                        if needsSMS {
                            HStack {
                                field("短信验证码", text: $store.smsCode, keyboard: .numberPad)
                                Button {
                                    Task { await store.requestCode() }
                                } label: {
                                    Text("获取验证码").font(.system(size: 12, weight: .semibold)).foregroundColor(p.accent)
                                        .padding(.horizontal, 10).padding(.vertical, 8)
                                        .background(p.accent.opacity(0.1)).cornerRadius(9)
                                }.buttonStyle(.plain)
                            }
                        }

                        // 品牌专属
                        switch store.brand {
                        case .qq:
                            if let data = Data(base64Encoded: store.qqImageBase64), let image = UIImage(data: data) {
                                Image(uiImage: image).resizable().scaledToFit().frame(height: 100).cornerRadius(8)
                            }
                            field("图形验证码（见上图）", text: $store.imageCode, keyboard: .default)
                            Button { Task { await store.sendQQSMS() } } label: {
                                Text("确认图形码并发短信").font(.system(size: 12, weight: .semibold)).foregroundColor(p.accent)
                            }
                        case .zhiyun:
                            field("设备验证码（如需）", text: $store.deviceCode, keyboard: .numberPad)
                            Button { Task { await store.verifyZhiyunDevice() } } label: {
                                Text("设备验证").font(.system(size: 12, weight: .semibold)).foregroundColor(p.accent)
                            }
                            field("车控 PIN（可留空免密）", text: $store.pin, keyboard: .default)
                        case .jetour:
                            field("车型代码（默认 KX65EV）", text: $store.modelCode, keyboard: .default)
                        case .chery:
                            Text("奇瑞可用密码登录，或短信登录（短信需先完成滑块验证）。")
                                .font(.system(size: 11)).foregroundColor(p.textSecondary)
                        }
                    }
                    .padding(16).background(p.card).cornerRadius(16)
                    .shadow(color: p.cardShadow, radius: 8, x: 0, y: 4)

                    // 登录按钮
                    Button {
                        Task { await store.login() }
                    } label: {
                        HStack {
                            if store.isBusy { ProgressView().tint(.white) }
                            Text(store.isBusy ? "登录中…" : "登录").font(.system(size: 16, weight: .bold))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                        .foregroundColor(.white)
                        .background(LinearGradient(colors: [Color(hex: "4f8bff"), Color(hex: "3f7bf0")], startPoint: .leading, endPoint: .trailing))
                        .cornerRadius(14)
                        .shadow(color: Color(hex: "3f7bf0").opacity(0.3), radius: 10, x: 0, y: 5)
                    }
                    .disabled(store.isBusy).buttonStyle(.plain)

                    if !store.status.isEmpty && store.status != "请选择品牌并登录" {
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle.fill")
                            Text(store.status).font(.system(size: 11))
                        }
                        .foregroundColor(p.textSecondary).padding(12)
                        .frame(maxWidth: .infinity)
                        .background(p.tipBg).cornerRadius(12)
                    }

                    Text("本应用为非官方实现，功能未经实车验证。请仅在你自己的车辆上使用，注意账号安全。")
                        .font(.system(size: 10)).foregroundColor(p.textSecondary)
                        .multilineTextAlignment(.center).padding(.horizontal, 12)
                }
                .padding(.horizontal, 16).padding(.bottom, 30)
            }
        }
    }

    private func sectionTitle(_ n: String, _ t: String) -> some View {
        HStack(spacing: 8) {
            Text(n).font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                .frame(width: 20, height: 20).background(p.accent).clipShape(Circle())
            Text(t).font(.system(size: 14, weight: .bold))
        }
    }

    private func field(_ placeholder: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(keyboard)
            .autocapitalization(.none)
            .disableAutocorrection(true)
            .textFieldStyle(.roundedBorder)
    }

    private var needsSMS: Bool {
        if store.brand == .qq || store.brand == .zhiyun { return true }
        return !store.usePassword
    }
}
