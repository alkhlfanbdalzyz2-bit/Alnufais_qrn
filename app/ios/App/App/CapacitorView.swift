import SwiftUI
import WebKit
import Capacitor

public struct CapacitorView: UIViewControllerRepresentable {
    public func makeUIViewController(context: Context) -> CAPBridgeViewController {
        NufaisViewController()
    }

    public func updateUIViewController(_ vc: CAPBridgeViewController, context: Context) {}
}

/// يحقن طبقة التطبيق (native-app.js) فوق الموقع.
final class NufaisViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(NufaisAudioPlugin())
        guard let controller = webView?.configuration.userContentController else { return }
        if let url = Bundle.main.url(forResource: "native-app", withExtension: "js", subdirectory: "public"),
           let source = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        #if DEBUG
        // للاختبار الآلي ولقطات الشاشة فقط، ولا يدخل في نسخة المتجر.
        if let js = ProcessInfo.processInfo.environment["NUFAIS_TEST_JS"] {
            let script = "window.addEventListener('load',function(){setTimeout(function(){\(js)},1500)});"
            controller.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        #endif
    }
}
