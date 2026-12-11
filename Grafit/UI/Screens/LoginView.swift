import SwiftUI
import WebKit

/// KRÉTA's own login page in a native web view (port of KretaLoginActivity).
/// The authorization code is captured from the redirect and never shown or stored.
struct LoginView: View {
    let onCode: (String, String) -> Void
    let onCancel: () -> Void
    @StateObject private var browser = LoginBrowser()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button("Vissza") { if !browser.goBack() { onCancel() } }
                    .buttonStyle(.bordered).tint(Color(red: 28 / 255, green: 33 / 255, blue: 29 / 255))
                Text("KRÉTA bejelentkezés").font(.system(size: 18))
                    .foregroundColor(Color(red: 28 / 255, green: 33 / 255, blue: 29 / 255))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 8)
                Button("Újratöltés") { browser.restart() }
                    .buttonStyle(.bordered).tint(Color(red: 28 / 255, green: 33 / 255, blue: 29 / 255))
            }
            .padding(.horizontal, 8).frame(height: 64)
            Text(browser.host).font(.system(size: 12)).foregroundColor(.gray)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 8)
            ProgressView(value: browser.progress).progressViewStyle(.linear).frame(height: 3)
                .opacity(browser.loading ? 1 : 0)
            if let notice = browser.notice {
                Text(notice).font(.system(size: 14)).foregroundColor(Color(red: 93 / 255, green: 47 / 255, blue: 28 / 255))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 12)
                    .background(Color(red: 1, green: 239 / 255, blue: 222 / 255))
            }
            LoginWebView(browser: browser).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color.white.ignoresSafeArea())
        .preferredColorScheme(.light)
        .onAppear {
            browser.onCode = { code, verifier in onCode(code, verifier) }
            browser.start()
        }
    }
}

@MainActor
final class LoginBrowser: NSObject, ObservableObject, WKNavigationDelegate {
    @Published var host = "idp.e-kreta.hu"
    @Published var progress = 0.0
    @Published var loading = false
    @Published var notice: String?
    var onCode: ((String, String) -> Void)?
    private(set) var webView: WKWebView?
    private let verifier = OAuth.random()
    private let state = OAuth.random()
    private var completed = false
    private var timeout: Task<Void, Never>?
    private var observation: NSKeyValueObservation?

    func make() -> WKWebView {
        if let webView { return webView }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = self
        view.backgroundColor = .white
        view.isOpaque = true
        view.allowsBackForwardNavigationGestures = true
        observation = view.observe(\.estimatedProgress, options: [.new]) { [weak self] v, _ in
            Task { @MainActor in
                self?.progress = v.estimatedProgress
                if v.estimatedProgress >= 1 { self?.finishLoading() }
            }
        }
        webView = view
        return view
    }

    func start() {
        guard !completed else { return }
        let view = webView ?? make()
        if view.url == nil { startLoading(); view.load(URLRequest(url: OAuth.loginUrl(verifier: verifier, state: state))) }
    }

    func restart() {
        guard !completed else { return }
        notice = nil
        let view = webView ?? make()
        view.stopLoading()
        startLoading()
        view.load(URLRequest(url: OAuth.loginUrl(verifier: verifier, state: state)))
    }

    func goBack() -> Bool {
        guard let webView, webView.canGoBack else { return false }
        webView.goBack(); return true
    }

    private func startLoading() {
        progress = 0; loading = true
        timeout?.cancel()
        timeout = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            guard !Task.isCancelled else { return }
            self?.notice = "A betöltés lassú. Az oldalt továbbra is használhatod, vagy válaszd az Újratöltés gombot."
            self?.loading = false
        }
    }
    private func finishLoading() { timeout?.cancel(); loading = false }

    /// Returns true when the navigation was handled here and must not load.
    private func handle(_ url: URL) -> Bool {
        let code: String?
        do { code = try OAuth.callbackCode(url, state: state) }
        catch { finishLoading(); notice = (error as? InvalidData)?.message ?? "Érvénytelen bejelentkezési válasz."; return true }
        if let code {
            if !completed { completed = true; finishLoading(); onCode?(code, verifier) }
            return true
        }
        if !OAuth.isBrowserNavigationAllowed(url) {
            finishLoading(); notice = "Ez a bejelentkezési hivatkozás nem támogatott."; return true
        }
        return false
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        let mainFrame = action.targetFrame?.isMainFrame ?? true
        decisionHandler(mainFrame && handle(url) ? .cancel : .allow)
    }
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        host = webView.url?.host ?? "KRÉTA"; startLoading()
    }
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        host = webView.url?.host ?? host; finishLoading()
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finishLoading() }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(error) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(error) }
    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if response.isForMainFrame, let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
            finishLoading(); notice = "A KRÉTA szolgáltatása hibát jelzett (\(http.statusCode)). Próbáld újra később."
        }
        decisionHandler(.allow)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        finishLoading(); notice = "A böngészőmotor leállt. Az Újratöltés gomb újraindítja a böngészőt."
    }

    private func failed(_ error: Error) {
        let e = error as NSError
        if e.domain == NSURLErrorDomain && e.code == NSURLErrorCancelled { return }
        if e.domain == "WebKitErrorDomain" && e.code == 102 { return }   // frame load interrupted by our own cancel
        finishLoading()
        if e.domain == NSURLErrorDomain && [NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasBadDate,
                                           NSURLErrorServerCertificateHasUnknownRoot, NSURLErrorServerCertificateNotYetValid, NSURLErrorSecureConnectionFailed].contains(e.code) {
            notice = "A bejelentkezési oldal biztonsági tanúsítványa nem ellenőrizhető."
        } else {
            notice = "A bejelentkezési oldal betöltése sikertelen (\(e.code)). Az Újratöltés gombbal újrapróbálhatod."
        }
    }
}

private struct LoginWebView: UIViewRepresentable {
    let browser: LoginBrowser
    func makeUIView(context: Context) -> WKWebView { browser.make() }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
