import SwiftUI
import WebKit
import Combine
import AppKit

@main
struct GrammarlyDesktopUnofficialApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup("Grammarly Desktop (Unofficial)") {
            ContentView()
                .frame(minWidth: 900, minHeight: 600)
                .environmentObject(WebContext.shared)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1200, height: 800)
        .commands {
            SidebarCommands()
            CommandMenu("Help") {
                Button("Google Privacy Policy") {
                    NSWorkspace.shared.open(URL(string: "https://policies.google.com/privacy")!)
                }
                Button("Google Terms of Service") {
                    NSWorkspace.shared.open(URL(string: "https://policies.google.com/terms")!)
                }
            }
        }
        Settings {
            SettingsView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            NSApp.windows.first?.makeKeyAndOrderFront(sender)
        }
        return true
    }
}

final class URLConfigurationStore {
    static let shared = URLConfigurationStore()
    private let defaults = UserDefaults.standard
    private let urlKey = "configuredURL"
    private let defaultURL = "https://app.grammarly.com/?source=doc-title-bar"

    private init() {}

    func getURL() -> URL {
        if let urlString = defaults.string(forKey: urlKey),
           let url = URL(string: urlString) {
            return url
        }
        return URL(string: defaultURL)!
    }

    func setURL(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString),
              let scheme = url.scheme,
              ["http", "https"].contains(scheme.lowercased()) else {
            return false
        }
        defaults.set(urlString, forKey: urlKey)
        return true
    }

    func hasConfiguredURL() -> Bool {
        return defaults.string(forKey: urlKey) != nil
    }

    func clearURL() {
        defaults.removeObject(forKey: urlKey)
    }
}

final class WebContext: ObservableObject {
    static let shared = WebContext()

    let processPool = WKProcessPool()
    let dataStore = WKWebsiteDataStore.default()
    @Published var startURL: URL
    @Published var allowAllDomains: Bool = false

    private init() {
        self.startURL = URLConfigurationStore.shared.getURL()
    }

    func updateURL(_ url: URL) {
        self.startURL = url
    }

    func clearCache() {
        let dataTypes = WKWebsiteDataStore.allWebsiteDataTypes()
        dataStore.removeData(ofTypes: dataTypes, modifiedSince: Date(timeIntervalSince1970: 0)) {
            print("WebView cache cleared")
        }
    }
}

struct URLConfigurationPromptView: View {
    @State private var urlString: String = ""
    @State private var urlError: String? = nil
    @Binding var showPrompt: Bool
    @EnvironmentObject var webContext: WebContext

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "globe")
                .font(.system(size: 60))
                .foregroundStyle(.blue)

            Text("Configure Website URL")
                .font(.title)
                .fontWeight(.bold)

            Text("Enter the website URL you want to load in this application")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 8) {
                TextField("https://example.com", text: $urlString)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 400)

                if let error = urlError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            HStack(spacing: 12) {
                Button("Use Default (Grammarly)") {
                    urlString = "https://app.grammarly.com/?source=doc-title-bar"
                    saveAndContinue()
                }
                .buttonStyle(.bordered)

                Button("Continue") {
                    saveAndContinue()
                }
                .buttonStyle(.borderedProminent)
                .disabled(urlString.isEmpty)
            }
        }
        .padding(40)
        .frame(width: 500, height: 350)
    }

    private func saveAndContinue() {
        if URLConfigurationStore.shared.setURL(urlString) {
            webContext.updateURL(URL(string: urlString)!)
            showPrompt = false
            NotificationCenter.default.post(name: .webHome, object: nil)
        } else {
            urlError = "Invalid URL. Must start with http:// or https://"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var webContext: WebContext
    @State private var showURLPrompt: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            if showURLPrompt {
                URLConfigurationPromptView(showPrompt: $showURLPrompt)
            } else {
                WebViewContainer(url: webContext.startURL)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button(action: { NotificationCenter.default.post(name: .webGoBack, object: nil) }) { Image(systemName: "chevron.left") }.help("Back")
                Button(action: { NotificationCenter.default.post(name: .webGoForward, object: nil) }) { Image(systemName: "chevron.right") }.help("Forward")
                Button(action: { NotificationCenter.default.post(name: .webReload, object: nil) }) { Image(systemName: "arrow.clockwise") }.help("Reload")
                Button(action: { NotificationCenter.default.post(name: .webHome, object: nil) }) { Image(systemName: "house") }.help("Home")
                Button(action: { webContext.clearCache() }) { Image(systemName: "trash") }.help("Clear Cache")
            }
        }
        .onAppear {
            // Show URL prompt only on first launch
            showURLPrompt = !URLConfigurationStore.shared.hasConfiguredURL()
        }
    }
}

struct SettingsView: View {
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var saved: Bool = false
    @State private var urlString: String = ""
    @State private var urlSaved: Bool = false
    @State private var urlError: String? = nil
    @State private var allowAllDomains: Bool = false
    @EnvironmentObject var webContext: WebContext

    var body: some View {
        Form {
            Section(header: Text("Website URL Configuration")) {
                TextField("Enter website URL (e.g., https://example.com)", text: $urlString)
                    .textContentType(.URL)
                Toggle("Allow navigation to all domains", isOn: $allowAllDomains)
                    .help("When disabled, only Grammarly and trusted domains are allowed")
                HStack {
                    Button("Save URL") {
                        if URLConfigurationStore.shared.setURL(urlString) {
                            webContext.updateURL(URL(string: urlString)!)
                            webContext.allowAllDomains = allowAllDomains
                            urlSaved = true
                            urlError = nil
                            // Post notification to reload the URL
                            NotificationCenter.default.post(name: .webHome, object: nil)
                        } else {
                            urlError = "Invalid URL. Must start with http:// or https://"
                            urlSaved = false
                        }
                    }
                    Button("Reset to Default") {
                        URLConfigurationStore.shared.clearURL()
                        urlString = URLConfigurationStore.shared.getURL().absoluteString
                        webContext.updateURL(URLConfigurationStore.shared.getURL())
                        urlSaved = false
                        urlError = nil
                        NotificationCenter.default.post(name: .webHome, object: nil)
                    }
                    if urlSaved { Text("Saved").foregroundStyle(.green) }
                    if let error = urlError { Text(error).foregroundStyle(.red).font(.caption) }
                }
            }

            Divider()

            Section(header: Text("Credentials (stored in Keychain)")) {
                TextField("Username (email)", text: $username)
                    .textContentType(.username)
                SecureField("Password", text: $password)
                    .textContentType(.password)
                HStack {
                    Button("Save") {
                        saved = KeychainCredentialsStore.shared.save(Credentials(username: username, password: password))
                    }
                    Button("Clear") {
                        KeychainCredentialsStore.shared.deleteAll()
                        username = ""
                        password = ""
                        saved = false
                    }
                    if saved { Text("Saved").foregroundStyle(.secondary) }
                }
            }
        }
        .padding(20)
        .onAppear {
            // Load credentials
            if let creds = KeychainCredentialsStore.shared.load() {
                username = creds.username
                password = creds.password
                saved = true
            }
            // Load URL configuration
            urlString = URLConfigurationStore.shared.getURL().absoluteString
            allowAllDomains = webContext.allowAllDomains
        }
        .frame(width: 600, height: 400)
    }
}

extension Notification.Name {
    static let webGoBack = Notification.Name("webGoBack")
    static let webGoForward = Notification.Name("webGoForward")
    static let webReload = Notification.Name("webReload")
    static let webHome = Notification.Name("webHome")
}

// Attempt basic Autofill: if credentials exist and we are on a Grammarly login page, fill the fields.
extension WKWebView {
    func tryAutofillIfNeeded() {
        guard let creds = KeychainCredentialsStore.shared.load(), let host = self.url?.host?.lowercased(), host.hasSuffix("grammarly.com") else { return }
        let js = "(function(){try{const ue=document.querySelector('input[type=email],input[name=email],input[name=username]');const pe=document.querySelector('input[type=password],input[name=password]');if(ue){ue.focus();ue.value='" + creds.username.replacingOccurrences(of: "'", with: "\\'") + "';} if(pe){pe.value='" + creds.password.replacingOccurrences(of: "'", with: "\\'") + "';} return true;}catch(e){return false;}})();"
        self.evaluateJavaScript(js, completionHandler: nil)
    }
}

struct WebViewContainer: NSViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> WKWebView {
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true

        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences = prefs
        config.websiteDataStore = WebContext.shared.dataStore
        config.processPool = WebContext.shared.processPool
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        // Present a modern Chrome UA to satisfy Grammarly's client-side checks
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/127.0.6533.88 Safari/537.36"
        webView.load(URLRequest(url: url))

        NotificationCenter.default.addObserver(forName: .webGoBack, object: nil, queue: .main) { [weak webView] _ in
            if webView?.canGoBack == true { webView?.goBack() }
        }
        NotificationCenter.default.addObserver(forName: .webGoForward, object: nil, queue: .main) { [weak webView] _ in
            if webView?.canGoForward == true { webView?.goForward() }
        }
        NotificationCenter.default.addObserver(forName: .webReload, object: nil, queue: .main) { [weak webView] _ in
            webView?.reload()
        }
        NotificationCenter.default.addObserver(forName: .webHome, object: nil, queue: .main) { [weak webView, url] _ in
            webView?.load(URLRequest(url: url))
        }

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // no-op
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let parent: WebViewContainer
        init(_ parent: WebViewContainer) { self.parent = parent }

        // Restrict main-frame navigation based on allowAllDomains setting
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let frame = navigationAction.targetFrame, frame.isMainFrame == false {
                decisionHandler(.allow)
                return
            }

            // If allowAllDomains is enabled, allow all navigation
            if WebContext.shared.allowAllDomains {
                decisionHandler(.allow)
                return
            }

            // Otherwise, restrict to Grammarly and trusted domains
            guard let host = navigationAction.request.url?.host?.lowercased() else { decisionHandler(.cancel); return }
            let allowedSuffixes = ["grammarly.com", "google.com", "gstatic.com", "recaptcha.net", "googleapis.com", "googleusercontent.com", "doubleclick.net", "googleanalytics.com", "intercom.io", "intercomcdn.com", "amplitude.com", "typekit.net", "cloudfront.net"]
            let isAllowed = allowedSuffixes.contains { sfx in host == sfx || host.hasSuffix("." + sfx) }
            if isAllowed {
                decisionHandler(.allow)
            } else if let url = navigationAction.request.url {
                // Open other domains in the default browser
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
            } else {
                decisionHandler(.cancel)
            }
        }

        @available(macOS 12.0, *)
        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if navigationResponse.canShowMIMEType {
                decisionHandler(.allow)
            } else {
                decisionHandler(.download)
            }
        }

        @available(macOS 12.0, *)
        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = DownloadHandler.delegate
        }

        @available(macOS 12.0, *)
        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = DownloadHandler.delegate
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                NSWorkspace.shared.open(url)
                return nil
            }
            // For window.open without URL, provide a temporary view to satisfy WebKit but do not keep it
            return nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.tryAutofillIfNeeded()
        }
        
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            print("Navigation failed: \(error.localizedDescription)")
        }
        
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            print("Provisional navigation failed: \(error.localizedDescription)")
        }
    }
}
