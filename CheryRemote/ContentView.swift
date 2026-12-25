import SwiftUI

// MARK: - 主标签
enum MainTab: Int, CaseIterable {
    case car = 0, scene = 1, mine = 2
}

struct ContentView: View {
    @StateObject private var store = VehicleStore()
    @AppStorage("themePreference") private var theme: ThemePreference = .system
    @State private var showSplash = true

    var body: some View {
        ZStack {
            Group {
                if store.loggedIn {
                    MainShell().environmentObject(store)
                } else {
                    LoginView().environmentObject(store)
                }
            }
            if showSplash {
                SplashView().transition(.opacity)
            }
        }
        .preferredColorScheme(colorScheme)
        .sheet(isPresented: $store.showSlider) {
            SliderSheetView().environmentObject(store)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                withAnimation { showSplash = false }
            }
        }
    }

    private var colorScheme: ColorScheme? {
        switch theme {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - 系统原生 TabView（爱车 / 场景 / 我的）
struct MainShell: View {
    @EnvironmentObject var store: VehicleStore
    @State private var tab: MainTab = .car

    var body: some View {
        TabView(selection: $tab) {
            NavigationView {
                CarHomeView()
                    .navigationTitle("爱车")
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("爱车", systemImage: "house.fill")
            }
            .tag(MainTab.car)

            NavigationView {
                ScenePageView()
                    .navigationTitle("场景")
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("场景", systemImage: "square.grid.2x2.fill")
            }
            .tag(MainTab.scene)

            NavigationView {
                MineView()
                    .navigationTitle("我的")
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("我的", systemImage: "person.crop.circle.fill")
            }
            .tag(MainTab.mine)
        }
        .environmentObject(store)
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
