import Foundation
import SwiftUI
import WebKit
import CheryVehicleSDK

/// 用 WKWebView 加载奇瑞官方滑块验证页，拦截 spBridge 回传的票据。
/// 官方页面生成的 ticket 才是奇瑞短信服务端认可的，避免自建页 AppId 不匹配导致 500。
struct SliderWebView: UIViewRepresentable {
    let url: URL
    let onMessage: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onMessage: onMessage)
    }

    func makeUIView(context: Context) -> WKWebView {
        let cc = WKUserContentController()
        cc.add(context.coordinator, name: "cherySlider")

        // 官方页通过 window.spBridge.postMessage 回传票据；在文档开始时强注入，
        // 覆盖页面自身定义，把消息转发到原生（与 SDK 官方验证控制器一致）。
        let shim = """
        if(window.top===window){
          Object.defineProperty(window,'spBridge',{
            value:{postMessage:function(message){window.webkit.messageHandlers.cherySlider.postMessage(String(message));}},
            configurable:false
          });
        }
        """
        cc.addUserScript(WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let config = WKWebViewConfiguration()
        config.userContentController = cc
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false

        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.bounces = false
        web.load(URLRequest(url: url))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "cherySlider")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        let onMessage: (String) -> Void
        init(onMessage: @escaping (String) -> Void) { self.onMessage = onMessage }

        func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "cherySlider",
                  let s = message.body as? String else { return }
            onMessage(s)
        }
    }
}
