import Foundation
import WebKit
import SwiftUI

@MainActor
final class BrowserTab: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let id = UUID()
    let webView: WKWebView
    @Published var title = "Nova aba"
    @Published var address = ""
    @Published var isLoading = false
    @Published var canGoBack = false
    @Published var canGoForward = false
    var groupID: UUID
    var isPrivate: Bool
    var isDesktopSite = false
    var onPageUpdate: ((String, String) -> Void)?
    var onOpenNewTab: ((WKWebViewConfiguration, URL?, URL?, Bool) -> WKWebView?)?
    var onClosePopup: (() -> Void)?

    init(focusEnabled: Bool, playbackRate: Double, configuration suppliedConfiguration: WKWebViewConfiguration? = nil, websiteDataStore: WKWebsiteDataStore? = nil, isPrivate: Bool = false, groupID: UUID) {
        self.isPrivate = isPrivate
        self.groupID = groupID
        let configuration: WKWebViewConfiguration
        if let suppliedConfiguration {
            configuration = suppliedConfiguration
        } else {
            let controller = WKUserContentController()
            controller.addUserScript(WKUserScript(source: Self.youtubeFocusScript(enabled: focusEnabled), injectionTime: .atDocumentStart, forMainFrameOnly: false))
            controller.addUserScript(WKUserScript(source: Self.playbackScript(rate: playbackRate), injectionTime: .atDocumentStart, forMainFrameOnly: false))
            configuration = WKWebViewConfiguration()
            configuration.userContentController = controller
            configuration.websiteDataStore = websiteDataStore ?? .default()
        }
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isInspectable = false
        webView.loadHTMLString(Self.startPage, baseURL: nil)
        setFocusEnabled(focusEnabled)
    }

    func load(_ url: URL) { webView.load(URLRequest(url: url)) }

    func setDesktopSite(_ enabled: Bool) {
        isDesktopSite = enabled
        webView.reload()
    }

    func setPageZoom(_ zoom: CGFloat) {
        webView.pageZoom = zoom
    }

    func find(_ text: String, completion: @escaping (Bool) -> Void) {
        let configuration = WKFindConfiguration()
        configuration.caseSensitive = false
        configuration.backwards = false
        configuration.wraps = true
        webView.find(text, configuration: configuration) { result in
            completion(result.matchFound)
        }
    }

    func createPDF(completion: @escaping (Data?) -> Void) {
        webView.createPDF(configuration: WKPDFConfiguration()) { result in
            switch result {
            case .success(let data): completion(data)
            case .failure: completion(nil)
            }
        }
    }

    func setFocusEnabled(_ enabled: Bool) {
        let value = enabled ? "true" : "false"
        webView.evaluateJavaScript("window.__nmFocusEnabled = \(value); window.dispatchEvent(new Event('nm-focus-change'));", completionHandler: nil)
    }

    func setPlaybackRate(_ rate: Double) {
        webView.evaluateJavaScript("window.__nmPlaybackRate = \(rate); document.querySelectorAll('video,audio').forEach(function(m){m.playbackRate=\(rate);});", completionHandler: nil)
    }

    func extractReader(readability: String, purifier: String, completion: @escaping (String?, String?) -> Void) {
        let script = """
        \(readability)
        \(purifier)
        (() => {
          try {
            const article = new Readability(document.cloneNode(true)).parse();
            if (!article || !article.content) return null;
            return {title: article.title || document.title || 'Leitura', byline: article.byline || '',
              content: DOMPurify.sanitize(article.content, {USE_PROFILES: {html: true}})};
          } catch (_) { return null; }
        })();
        """
        webView.evaluateJavaScript(script) { result, error in
            if let error { completion(nil, error.localizedDescription); return }
            guard let article = result as? [String: Any],
                  let title = article["title"] as? String,
                  let content = article["content"] as? String else {
                completion(nil, "Não foi possível identificar o conteúdo principal desta página.")
                return
            }
            let rawByline = article["byline"] as? String ?? ""
            let byline = rawByline.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
            let safeTitle = title.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
            let html = """
            <!doctype html><html lang="pt-BR"><meta name="viewport" content="width=device-width,initial-scale=1">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src https: data:; style-src 'unsafe-inline';">
            <title>\(safeTitle)</title><style>
            :root{color-scheme:light dark}body{font:19px/1.75 -apple-system,sans-serif;max-width:720px;margin:0 auto;padding:28px 22px 60px;background:#171717;color:#eee}
            h1{font-size:1.8em;line-height:1.2}h2,h3{line-height:1.3;margin-top:1.8em}img{max-width:100%;height:auto;border-radius:10px}
            a{color:#8ab4f8}pre{overflow:auto;padding:14px;background:#292929;border-radius:10px}blockquote{border-left:3px solid #777;padding-left:16px;color:#bbb}
            .byline{color:#aaa;font-size:.9em;margin-bottom:2em}</style>
            <body><article><h1>\(safeTitle)</h1><div class="byline">\(byline)</div>\(content)</article></body></html>
            """
            completion(html, nil)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true; refreshNavigationState()
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false; refreshNavigationState()
        title = webView.title?.isEmpty == false ? webView.title! : "Página"
        address = webView.url?.absoluteString ?? ""
        onPageUpdate?(title, address)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false; refreshNavigationState()
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false; refreshNavigationState()
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // WebKit não expõe um sinal universal de gesto para window.open.
        // Link e envio de formulário são os sinais nativos mais confiáveis disponíveis.
        let hasUserGesture = navigationAction.navigationType == .linkActivated ||
            navigationAction.navigationType == .formSubmitted
        return onOpenNewTab?(configuration, navigationAction.request.url, webView.url, hasUserGesture)
    }

    func webViewDidClose(_ webView: WKWebView) {
        onClosePopup?()
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences,
                 decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        if let scheme = navigationAction.request.url?.scheme?.lowercased(), ["javascript", "file"].contains(scheme) {
            decisionHandler(.cancel, preferences)
        } else {
            preferences.preferredContentMode = isDesktopSite ? .desktop : .mobile
            decisionHandler(.allow, preferences)
        }
    }
    private func refreshNavigationState() {
        canGoBack = webView.canGoBack; canGoForward = webView.canGoForward
    }

    private static let startPage = """
    <!doctype html><html><meta name="viewport" content="width=device-width,initial-scale=1"><style>
    body{margin:0;background:#101114;color:#f4f4f5;font:16px -apple-system;text-align:center;padding:25vh 24px 0}
    h1{font-size:30px}p{color:#a1a1aa}</style><body><h1>Navegador Maluco</h1><p>Pesquise ou digite um endereço acima.</p></body></html>
    """

    private static func youtubeFocusScript(enabled: Bool) -> String {
        let initial = enabled ? "true" : "false"
        return """
    (() => {
      if (window.__nmFocusInstalled) return;
      window.__nmFocusInstalled = true;
      window.__nmFocusEnabled = \(initial);
      const style = document.createElement('style');
      style.id = 'nm-focus-style';
      style.textContent = 'ytd-browse[page-subtype="home"] ytd-rich-grid-renderer,ytd-browse[page-subtype="home"] ytd-reel-shelf-renderer,ytd-watch-next-secondary-results-renderer,ytd-reel-shelf-renderer,ytm-rich-grid-renderer,ytm-reel-shelf-renderer{display:none!important}ytd-guide-entry-renderer a[href^="/shorts"],a[href^="/shorts"]{display:none!important}';
      (document.head || document.documentElement).appendChild(style);
      const apply = () => { style.disabled = !window.__nmFocusEnabled; };
      window.addEventListener('nm-focus-change', apply);
      apply();
      new MutationObserver(apply).observe(document.documentElement,{childList:true,subtree:true});
    })();
    """
    }

    private static func playbackScript(rate: Double) -> String {
        """
        (() => {
          window.__nmPlaybackRate = \(rate);
          const apply = root => {
            if (!root) return;
            if (root.matches && root.matches('video,audio')) root.playbackRate = window.__nmPlaybackRate || 1;
            if (root.querySelectorAll) root.querySelectorAll('video,audio').forEach(m => {m.playbackRate = window.__nmPlaybackRate || 1;});
          };
          document.addEventListener('play', e => apply(e.target), true);
          document.addEventListener('loadedmetadata', e => apply(e.target), true);
          new MutationObserver(records => records.forEach(r => r.addedNodes.forEach(apply))).observe(document.documentElement,{childList:true,subtree:true});
          apply(document);
        })();
        """
    }
}
