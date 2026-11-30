import UIKit
import WebKit

final class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private let home = URL(string: "https://plan-ops-x7k2.pages.dev")!
    private var web: WKWebView!

    private let shim = """
    (function(){
      function send(name, blob){
        var r = new FileReader();
        r.onloadend = function(){
          var b64 = String(r.result).split(',')[1] || '';
          window.webkit.messageHandlers.save.postMessage({name: name, data: b64});
        };
        r.readAsDataURL(blob);
      }
      var orig = HTMLAnchorElement.prototype.click;
      HTMLAnchorElement.prototype.click = function(){
        var a = this;
        if (a.href && a.href.indexOf('blob:') === 0) {
          fetch(a.href).then(function(x){return x.blob();}).then(function(b){
            send(a.download || 'file', b);
          });
          return;
        }
        return orig.apply(this, arguments);
      };
      document.addEventListener('click', function(e){
        var a = e.target.closest && e.target.closest('a');
        if (a && a.href && a.href.indexOf('blob:') === 0) {
          e.preventDefault();
          fetch(a.href).then(function(x){return x.blob();}).then(function(b){
            send(a.download || 'file', b);
          });
        }
      }, true);
      var oo = window.open;
      window.open = function(u){
        if (u && String(u).indexOf('blob:') === 0) {
          fetch(u).then(function(x){return x.blob();}).then(function(b){ send('file.pdf', b); });
          return null;
        }
        return oo.apply(window, arguments);
      };
    })();
    """

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.07, green: 0.09, blue: 0.12, alpha: 1)
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = WKWebsiteDataStore.default()
        cfg.allowsInlineMediaPlayback = true
        let uc = WKUserContentController()
        uc.addUserScript(WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        uc.add(self, name: "save")
        cfg.userContentController = uc
        web = WKWebView(frame: .zero, configuration: cfg)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .automatic
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        web.load(URLRequest(url: home))
    }

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "save", let d = message.body as? [String: Any],
              let b64 = d["data"] as? String, let data = Data(base64Encoded: b64) else { return }
        var name = (d["name"] as? String) ?? "file"
        if name.isEmpty { name = "file" }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? data.write(to: url)
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        vc.popoverPresentationController?.sourceView = view
        vc.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        present(vc, animated: true)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let u = navigationAction.request.url, let s = u.scheme, ["tel", "mailto", "sms", "whatsapp"].contains(s) {
            UIApplication.shared.open(u)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
}
