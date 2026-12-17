import Foundation
import SwiftUI
import WebKit
import CheryVehicleSDK

/// 承载奇瑞腾讯滑块验证码的 WebView。
/// 加载 SDK 自带的安全验证 HTML，用户拖动滑块后，
/// 通过 spBridge 把票据回传给 SDK 校验，成功后即可发送短信。
struct SliderWebView: UIViewRepresentable {
    let html: String
    let sourceURL: URL
    let bootstrap: String
    let onMessage: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onMessage: onMessage)
    }

    func makeUIView(context: Context) -> WKWebView {
        let cc = WKUserContentController()
        cc.add(context.coordinator, name: "spBridge")

        // 注入 nonce（SDK 生成的 bootstrap 脚本，必须最先执行）
        let bootstrapScript = WKUserScript(
            source: bootstrap, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        cc.addUserScript(bootstrapScript)

        // 把网页里 window.spBridge.postMessage 转发到原生
        let shim = """
        (function(){
          if (!window.spBridge) {
            window.spBridge = {
              postMessage: function(m){
                try { window.webkit.messageHandlers.spBridge.postMessage(String(m)); } catch(e) {}
              }
            };
          }
        })();
        """
        cc.addUserScript(WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let config = WKWebViewConfiguration()
        config.userContentController = cc
        let web = WKWebView(frame: .zero, configuration: config)
        web.loadHTMLString(html, baseURL: sourceURL)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "spBridge")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        let onMessage: (String, URL) -> Void
        init(onMessage: @escaping (String, URL) -> Void) { self.onMessage = onMessage }

        func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let s = message.body as? String else { return }
            onMessage(s)
        }
    }
}
