import SwiftUI
import SceneKit
import UIKit
import UniformTypeIdentifiers
import ModelIO

// MARK: - UIColor 十六进制
extension UIColor {
    convenience init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var n: UInt64 = 0
        Scanner(string: h).scanHexInt64(&n)
        let a, r, g, b: UInt64
        switch h.count {
        case 3:  (a, r, g, b) = (255, (n >> 8) * 17, (n >> 4 & 0xF) * 17, (n & 0xF) * 17)
        case 6:  (a, r, g, b) = (255, n >> 16, n >> 8 & 0xFF, n & 0xFF)
        case 8:  (a, r, g, b) = (n >> 24, n >> 16 & 0xFF, n >> 8 & 0xFF, n & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, alpha: Double(a) / 255)
    }
}

// MARK: - 内置车型 / 车漆
enum CarModelPreset: String, CaseIterable, Identifiable {
    case t9w = "瑞虎9"
    case t9b = "曜石黑"
    case t8 = "瑞虎8"
    case t7 = "瑞虎7"

    var id: String { rawValue }
    var paint: UIColor {
        switch self {
        case .t9w: return UIColor(hex: "e8eaed")
        case .t9b: return UIColor(hex: "2b3038")
        case .t8:  return UIColor(hex: "c9d2dc")
        case .t7:  return UIColor(hex: "c94330")
        }
    }
    var bodyLength: CGFloat { self == .t8 ? 4.45 : (self == .t7 ? 4.25 : 4.65) }
    var bodyHeight: CGFloat { self == .t7 ? 0.62 : 0.74 }
}

// MARK: - 3D 车模配置
struct Car3DConfig {
    var preset: CarModelPreset = .t9w
    var customPaint: UIColor? = nil
    var modelFile: String = ""   // Documents 中的自定义模型文件名（.usdz/.scn/.obj）
    var imageFile: String = ""   // Documents 中的自定义图片文件名

    var paint: UIColor { customPaint ?? preset.paint }
}

// MARK: - 程序化构建 SUV 场景
func buildCarScene(_ config: Car3DConfig) -> SCNScene {
    let scene = SCNScene()
    scene.background = nil

    // 相机
    let camera = SCNCamera()
    camera.fieldOfView = 38
    let camNode = SCNNode()
    camNode.camera = camera
    camNode.position = SCNVector3(6.2, 2.6, 6.6)
    camNode.look(at: SCNVector3(0, 0.55, 0))
    scene.rootNode.addChildNode(camNode)

    // 灯光
    let ambient = SCNLight(); ambient.type = .ambient; ambient.intensity = 850
    let ambNode = SCNNode(); ambNode.light = ambient; scene.rootNode.addChildNode(ambNode)
    let key = SCNLight(); key.type = .directional; key.intensity = 1200
    let keyNode = SCNNode(); keyNode.light = key; keyNode.position = SCNVector3(5, 8, 4); scene.rootNode.addChildNode(keyNode)
    let fill = SCNLight(); fill.type = .directional; fill.intensity = 450
    let fillNode = SCNNode(); fillNode.light = fill; fillNode.position = SCNVector3(-6, 4, -5); scene.rootNode.addChildNode(fillNode)

    // 自定义模型优先（.usdz/.scn 直接加载；.obj 经 ModelIO 转换）
    if !config.modelFile.isEmpty, let url = Car3DStorage.url(for: config.modelFile) {
        let custom: SCNScene?
        if url.pathExtension.lowercased() == "obj" {
            let asset = MDLAsset(url: url)
            custom = try? SCNScene(mdlAsset: asset)
        } else {
            custom = try? SCNScene(url: url)
        }
        if let custom = custom {
            let holder = SCNNode()
            for child in custom.rootNode.childNodes { holder.addChildNode(child.clone()) }
            let (bmin, bmax) = holder.boundingBox
            let dx = bmax.x - bmin.x, dy = bmax.y - bmin.y, dz = bmax.z - bmin.z
            let m = Swift.max(dx, dy, dz, 0.001)
            let s = CGFloat(4.6 / m)
            holder.scale = SCNVector3(s, s, s)
            holder.position = SCNVector3(-(bmin.x + bmax.x) / 2 * s, -(bmin.y + bmax.y) / 2 * s + 0.55, -(bmin.z + bmax.z) / 2 * s)
            scene.rootNode.addChildNode(holder)
            return scene
        }
    }

    let paint = SCNMaterial()
    paint.diffuse.contents = config.paint
    paint.metalness = 0.55
    paint.roughness = 0.28
    let glass = SCNMaterial()
    glass.diffuse.contents = UIColor(hex: "1a2633")
    glass.metalness = 0.3
    glass.roughness = 0.08
    glass.transparency = 0.92
    let trim = SCNMaterial()
    trim.diffuse.contents = UIColor(hex: "22262c")
    trim.roughness = 0.55
    let chrome = SCNMaterial()
    chrome.diffuse.contents = UIColor(hex: "d8dde3")
    chrome.metalness = 0.9
    chrome.roughness = 0.15
    let tire = SCNMaterial()
    tire.diffuse.contents = UIColor(hex: "16181b")
    tire.roughness = 0.85
    let lamp = SCNMaterial()
    lamp.diffuse.contents = UIColor(hex: "eaf6ff")
    lamp.emission.contents = UIColor(hex: "88bbff")
    lamp.emission.intensity = 0.45
    let tail = SCNMaterial()
    tail.diffuse.contents = UIColor(hex: "ff3b30")
    tail.emission.contents = UIColor(hex: "aa1100")
    tail.emission.intensity = 0.5

    let car = SCNNode()
    let L = config.preset.bodyLength, W: CGFloat = 1.92, H = config.preset.bodyHeight

    func box(_ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ m: SCNMaterial,
             _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) {
        let g = SCNBox(width: w, height: h, length: d, chamferRadius: 0.06)
        g.materials = [m]
        let o = SCNNode(geometry: g)
        o.position = SCNVector3(x, y, z)
        car.addChildNode(o)
    }

    // 下车身
    box(W, H, L, paint, 0, 0.5 + H / 2, 0)
    // 侧裙
    box(W + 0.04, 0.12, L * 0.84, trim, 0, 0.46, 0)
    // 车顶座舱
    box(W * 0.86, 0.62, L * 0.56, paint, 0, 0.5 + H + 0.28, -0.12)
    // 前/后风挡 + 侧窗
    box(W * 0.82, 0.5, L * 0.16, glass, 0, 0.5 + H + 0.28, L * 0.2)
    box(W * 0.82, 0.46, L * 0.12, glass, 0, 0.5 + H + 0.26, -L * 0.34)
    box(0.03, 0.44, L * 0.5, glass, W * 0.43, 0.5 + H + 0.28, -0.12)
    box(0.03, 0.44, L * 0.5, glass, -W * 0.43, 0.5 + H + 0.28, -0.12)
    // 前脸格栅 + 大灯
    box(W * 0.72, 0.2, 0.06, trim, 0, 0.62, L / 2 + 0.01)
    box(0.34, 0.14, 0.06, lamp, W * 0.32, 0.72, L / 2 + 0.02)
    box(0.34, 0.14, 0.06, lamp, -W * 0.32, 0.72, L / 2 + 0.02)
    // 尾灯
    box(0.36, 0.12, 0.05, tail, W * 0.34, 0.78, -L / 2 - 0.01)
    box(0.36, 0.12, 0.05, tail, -W * 0.34, 0.78, -L / 2 - 0.01)
    // 行李架
    box(0.05, 0.05, L * 0.42, chrome, W * 0.32, 0.5 + H + 0.62, -0.12)
    box(0.05, 0.05, L * 0.42, chrome, -W * 0.32, 0.5 + H + 0.62, -0.12)
    // 车轮
    let wheelGeo = SCNCylinder(radius: 0.36, height: 0.22)
    wheelGeo.materials = [tire]
    let rimGeo = SCNCylinder(radius: 0.21, height: 0.23)
    rimGeo.materials = [chrome]
    for x in [-W / 2 + 0.02, W / 2 - 0.02] {
        for z in [-L * 0.31, L * 0.31] {
            let w = SCNNode(geometry: wheelGeo)
            w.rotation = SCNVector3(0, 0, Double.pi / 2)
            w.position = SCNVector3(x, 0.36, z)
            car.addChildNode(w)
            let r = SCNNode(geometry: rimGeo)
            r.rotation = SCNVector3(0, 0, Double.pi / 2)
            r.position = SCNVector3(x, 0.36, z)
            car.addChildNode(r)
        }
    }

    scene.rootNode.addChildNode(car)
    return scene
}

// MARK: - 本地文件存储
enum Car3DStorage {
    static func dir() -> URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("car3d", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func url(for name: String) -> URL? {
        guard !name.isEmpty else { return nil }
        let u = dir().appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }
    @discardableResult
    static func save(from src: URL, as name: String) -> Bool {
        guard let dst = url(for: name) else { return false }
        try? FileManager.default.removeItem(at: dst)
        do { try FileManager.default.copyItem(at: src, to: dst); return true }
        catch { return false }
    }
    static func image(for name: String) -> UIImage? {
        guard let u = url(for: name) else { return nil }
        return UIImage(contentsOfFile: u.path)
    }
}

// MARK: - SceneKit 容器
struct SceneKitCarView: UIViewRepresentable {
    let config: Car3DConfig

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView()
        v.backgroundColor = UIColor(hex: "133a5a")
        v.allowsCameraControl = true
        v.defaultCameraController.interactionMode = .orbitTurntable
        v.defaultCameraController.maximumVerticalAngle = 1.35
        v.defaultCameraController.minimumVerticalAngle = 0.15
        v.antialiasingMode = .multisampling4X
        v.autoenablesDefaultLighting = false
        return v
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        if let img = Car3DStorage.image(for: config.imageFile) {
            uiView.scene = nil
            let iv = UIImageView(image: img)
            iv.contentMode = .scaleAspectFill
            iv.frame = uiView.bounds
            iv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            uiView.subviews.filter { $0 is UIImageView }.forEach { $0.removeFromSuperview() }
            uiView.addSubview(iv)
        } else {
            uiView.subviews.filter { $0 is UIImageView }.forEach { $0.removeFromSuperview() }
            uiView.scene = buildCarScene(config)
        }
    }
}

// MARK: - 文件选择器（自定义 3D 模型 / 图片）
struct Car3DPicker: UIViewControllerRepresentable {
    let completion: (URL) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let exts = ["usdz", "scn", "obj", "png", "jpg", "jpeg"]
        let types = exts.compactMap { UTType(filenameExtension: $0) }
        let vc = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        vc.delegate = context.coordinator
        vc.allowsMultipleSelection = false
        return vc
    }
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: Car3DPicker
        init(_ p: Car3DPicker) { parent = p }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let u = urls.first { parent.completion(u) }
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.onCancel()
        }
    }
}

// MARK: - 3D 车模卡（含车型/车漆切换 + 自定义 + 全屏）
struct Car3DHeroCard: View {
    @EnvironmentObject var store: VehicleStore
    @AppStorage("car3dPreset") private var presetRaw: String = CarModelPreset.t9w.rawValue
    @AppStorage("car3dPaintHex") private var paintHex: String = ""
    @AppStorage("car3dModelFile") private var modelFile: String = ""
    @AppStorage("car3dImageFile") private var imageFile: String = ""

    @State private var showFullscreen = false
    @State private var showCustomize = false
    @State private var showPicker = false
    @State private var pendingURL: URL? = nil
    @State private var pickerMsg = ""

    private var config: Car3DConfig {
        Car3DConfig(
            preset: CarModelPreset(rawValue: presetRaw) ?? .t9w,
            customPaint: paintHex.isEmpty ? nil : UIColor(hex: paintHex),
            modelFile: modelFile,
            imageFile: imageFile
        )
    }

    private var presets: [CarModelPreset] { CarModelPreset.allCases }
    private let paints: [(String, String)] = [
        ("珍珠白", "e8eaed"), ("曜石黑", "2b3038"), ("冰川银", "c9d2dc"),
        ("赤焰红", "c94330"), ("深海蓝", "244a72"), ("极光绿", "2f7a5a")
    ]

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                SceneKitCarView(config: config)
                    .frame(height: 128)
                    .clipped()
                HStack(spacing: 6) {
                    Button { showCustomize = true } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 28, height: 28)
                            .background(.regularMaterial, in: Circle())
                    }
                    Button { showFullscreen = true } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 28, height: 28)
                            .background(.regularMaterial, in: Circle())
                    }
                }
                .padding(9)
                Text("‹ 拖拽旋转 360° · 双指缩放 ›")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.8))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, 5)
                    .frame(height: 128, alignment: .bottom)
                    .allowsHitTesting(false)
            }
            // 车型/车漆切换条
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(presets) { item in
                        Button {
                            presetRaw = item.rawValue
                            paintHex = ""
                            modelFile = ""
                            imageFile = ""
                        } label: {
                            Text(item.rawValue)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(presetRaw == item.rawValue && modelFile.isEmpty && imageFile.isEmpty ? .white : .primary)
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(presetRaw == item.rawValue && modelFile.isEmpty && imageFile.isEmpty ? Color.blue : Color(.secondarySystemGroupedBackground))
                                .clipShape(Capsule())
                        }.buttonStyle(.plain)
                    }
                    if !modelFile.isEmpty || !imageFile.isEmpty {
                        Text("自定义").font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white).padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Color.blue).clipShape(Capsule())
                    }
                    Spacer(minLength: 2)
                    Button { showCustomize = true } label: {
                        Text("＋ 自定义").font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.blue).padding(.horizontal, 9).padding(.vertical, 5)
                            .background(Color(.secondarySystemGroupedBackground)).clipShape(Capsule())
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
            }
            // 油量 / 续航 / 里程
            HStack(spacing: 0) {
                stat(num: fmt(store.realFuel, unit: "%"), label: "油量")
                sep
                stat(num: fmt(store.realRange, unit: ""), label: "续航 km")
                sep
                stat(num: fmt(store.realOdometer, unit: ""), label: "里程 km")
            }
            .padding(.vertical, 10)
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .sheet(isPresented: $showFullscreen) {
            FullscreenCar3D(config: config)
        }
        .sheet(isPresented: $showCustomize) {
            customizeSheet
        }
        .sheet(isPresented: $showPicker) {
            Car3DPicker { url in
                pendingURL = url
                showPicker = false
                savePending(url)
            } onCancel: {
                showPicker = false
            }
        }
    }

    private func fmt(_ v: Double?, unit: String) -> String {
        guard let v = v else { return "—" }
        return "\(Int(v.rounded()))" + unit
    }
    private func stat(num: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(num).font(.system(size: 20, weight: .bold)).foregroundStyle(.primary)
            Text(label).font(.system(size: 10)).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity)
    }
    private var sep: some View {
        Rectangle().fill(Color(.separator)).frame(width: 1, height: 28)
    }

    private func savePending(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        let isImage = ["png", "jpg", "jpeg"].contains(ext)
        let name = "custom_\(Int(Date().timeIntervalSince1970)).\(ext)"
        guard Car3DStorage.save(from: url, as: name) else {
            pickerMsg = "导入失败，请重试"
            return
        }
        if isImage {
            imageFile = name
            modelFile = ""
        } else {
            modelFile = name
            imageFile = ""
        }
        pickerMsg = "已导入自定义\(isImage ? "图片" : "3D 模型")"
    }

    private var customizeSheet: some View {
        NavigationView {
            List {
                Section("自定义车漆") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 60))], spacing: 12) {
                        ForEach(paints, id: \.1) { p in
                            Button {
                                paintHex = p.1
                                modelFile = ""
                                imageFile = ""
                            } label: {
                                VStack(spacing: 5) {
                                    Circle().fill(Color(hex: p.0))
                                        .frame(width: 32, height: 32)
                                        .overlay(Circle().stroke(paintHex == p.1 ? Color.blue : Color(.separator), lineWidth: paintHex == p.1 ? 3 : 1))
                                    Text(p.0).font(.system(size: 10)).foregroundStyle(.primary)
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section("导入自定义模型或图片") {
                    Button { showPicker = true } label: {
                        Label("从文件选择 .usdz / .scn / .obj / 图片", systemImage: "folder.badge.plus")
                    }
                    if !pickerMsg.isEmpty {
                        Text(pickerMsg).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    if !modelFile.isEmpty || !imageFile.isEmpty {
                        Button(role: .destructive) {
                            modelFile = ""; imageFile = ""; pickerMsg = ""
                        } label: {
                            Label("恢复内置车模", systemImage: "arrow.counterclockwise")
                        }
                    }
                }
                Section {
                    Text("自定义 3D 模型建议为 .usdz 或 .scn 格式；.obj 需自带材质。也可导入一张车模图片作为卡片背景。文件仅保存在本机。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("自定义车模")
            .navigationBarItems(trailing: Button("完成") { showCustomize = false })
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - 全屏 3D 车模
struct FullscreenCar3D: View {
    let config: Car3DConfig
    @Environment(\.presentationMode) private var presentation
    var body: some View {
        ZStack(alignment: .topTrailing) {
            SceneKitCarView(config: config)
                .background(Color(hex: "0d2740").ignoresSafeArea())
            Button { presentation.wrappedValue.dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(20)
            }
            Text("拖拽旋转 · 双指缩放")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.7))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 30)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .allowsHitTesting(false)
        }
    }
}
