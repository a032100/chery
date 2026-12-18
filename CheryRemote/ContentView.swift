import SwiftUI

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
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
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

// MARK: - 主框架（自定义悬浮 TabBar）
struct MainShell: View {
    @EnvironmentObject var store: VehicleStore
    @State private var tab: MainTab = .car

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .car: CarHomeView()
                case .scene: ScenePageView()
                case .mine: MineView()
                }
            }
            .environmentObject(store)
            BottomTabBar(selection: $tab)
                .padding(.bottom, 18)
        }
    }
}

// MARK: - 奇瑞滑块验证弹层（使用 SDK 官方验证页）
struct SliderSheetView: View {
    @EnvironmentObject var store: VehicleStore

    var body: some View {
        NavigationView {
            ZStack {
                if let session = store.sliderSession {
                    SliderCaptchaView(presentation: .official, session: session) { result in
                        switch result {
                        case .success(let verified):
                            Task { await store.completeSlider(verified) }
                        case .failure(let error):
                            store.failSlider(error)
                        }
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
