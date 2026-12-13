// FloatBrowser — a small always-on-top browser that also shows over full-screen apps.
import Cocoa
import WebKit

final class FloatPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    // Route Cmd+C/V/X/A/Z, Cmd+L etc. through the menu even when the app isn't "active".
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let menu = NSApp.mainMenu, menu.performKeyEquivalent(with: event) { return true }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, NSTextFieldDelegate {
    var panel: FloatPanel!
    var webView: WKWebView!
    var urlField: NSTextField!
    var toolbar: NSStackView!
    var statusItem: NSStatusItem!
    let defaults = UserDefaults.standard
    let homeURL = "https://www.youtube.com"

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        buildPanel()
        buildStatusItem()

        let start = defaults.string(forKey: "lastURL") ?? homeURL
        load(start)
        panel.alphaValue = CGFloat(defaults.object(forKey: "opacity") as? Double ?? 1.0)
        if defaults.bool(forKey: "toolbarHidden") { setToolbar(hidden: true) }
        panel.orderFrontRegardless()
    }

    // MARK: Window

    func buildPanel() {
        let frame = NSRect(x: 0, y: 0, width: 480, height: 300)
        panel = FloatPanel(contentRect: frame,
                           styleMask: [.titled, .closable, .resizable, .miniaturizable, .utilityWindow, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.title = "FloatBrowser"
        panel.level = .floating
        // The key part: join every Space, including other apps' full-screen Spaces.
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = false
        panel.isMovableByWindowBackground = false
        panel.minSize = NSSize(width: 220, height: 140)
        panel.delegate = self
        panel.isReleasedWhenClosed = false

        if !panel.setFrameUsingName("FloatBrowserFrame"), let screen = NSScreen.main {
            let v = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: v.maxX - frame.width - 20, y: v.minY + 20))
        }
        panel.setFrameAutosaveName("FloatBrowserFrame")

        // Toolbar
        let back = button("chevron.left", #selector(goBack))
        let fwd = button("chevron.right", #selector(goForward))
        let reload = button("arrow.clockwise", #selector(reloadPage))
        urlField = NSTextField()
        urlField.placeholderString = "Enter address or search"
        urlField.bezelStyle = .roundedBezel
        urlField.controlSize = .small
        urlField.font = .systemFont(ofSize: 11)
        urlField.delegate = self
        urlField.target = self
        urlField.action = #selector(urlEntered)
        urlField.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let slider = NSSlider(value: defaults.object(forKey: "opacity") as? Double ?? 1.0,
                              minValue: 0.25, maxValue: 1.0, target: self, action: #selector(opacityChanged(_:)))
        slider.controlSize = .mini
        slider.toolTip = "Opacity"
        slider.widthAnchor.constraint(equalToConstant: 60).isActive = true
        let hide = button("rectangle.compress.vertical", #selector(toggleToolbar))
        hide.toolTip = "Hide toolbar (⌘⇧T)"

        toolbar = NSStackView(views: [back, fwd, reload, urlField, slider, hide])
        toolbar.orientation = .horizontal
        toolbar.spacing = 4
        toolbar.edgeInsets = NSEdgeInsets(top: 3, left: 6, bottom: 3, right: 6)

        // Web view
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()          // keeps you logged in between launches
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsAirPlayForMediaPlayback = true
        config.preferences.isElementFullscreenEnabled = false // video stays inside the small window
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsMagnification = true
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

        let stack = NSStackView(views: [toolbar, webView])
        stack.orientation = .vertical
        stack.spacing = 0
        stack.alignment = .leading
        toolbar.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        webView.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        panel.contentView = stack
    }

    func button(_ symbol: String, _ action: Selector) -> NSButton {
        let b = NSButton(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil)!, target: self, action: action)
        b.bezelStyle = .accessoryBarAction
        b.isBordered = false
        b.controlSize = .small
        return b
    }

    // MARK: Menus

    func buildMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem(); main.addItem(appItem)
        let app = NSMenu()
        app.addItem(withTitle: "Quit FloatBrowser", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = app

        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit

        let viewItem = NSMenuItem(); main.addItem(viewItem)
        let view = NSMenu(title: "View")
        view.addItem(withTitle: "Open Location", action: #selector(focusURL), keyEquivalent: "l")
        view.addItem(withTitle: "Reload", action: #selector(reloadPage), keyEquivalent: "r")
        view.addItem(withTitle: "Back", action: #selector(goBack), keyEquivalent: "[")
        view.addItem(withTitle: "Forward", action: #selector(goForward), keyEquivalent: "]")
        view.addItem(withTitle: "Toggle Toolbar", action: #selector(toggleToolbar), keyEquivalent: "T")
        view.addItem(withTitle: "More Transparent", action: #selector(lessOpaque), keyEquivalent: "-")
        view.addItem(withTitle: "Less Transparent", action: #selector(moreOpaque), keyEquivalent: "=")
        view.addItem(withTitle: "Hide Window", action: #selector(toggleWindow), keyEquivalent: "w")
        viewItem.submenu = view

        NSApp.mainMenu = main
    }

    func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "pip", accessibilityDescription: "FloatBrowser")
        let m = NSMenu()
        m.addItem(withTitle: "Show / Hide Window", action: #selector(toggleWindow), keyEquivalent: "")
        m.addItem(withTitle: "Show / Hide Toolbar", action: #selector(toggleToolbar), keyEquivalent: "")
        m.addItem(.separator())
        for (title, value) in [("Opacity 100%", 1.0), ("Opacity 80%", 0.8), ("Opacity 60%", 0.6), ("Opacity 40%", 0.4)] {
            let item = NSMenuItem(title: title, action: #selector(setOpacityFromMenu(_:)), keyEquivalent: "")
            item.representedObject = value
            item.target = self
            m.addItem(item)
        }
        m.addItem(.separator())
        m.addItem(withTitle: "Go to YouTube", action: #selector(goHome), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: "Quit FloatBrowser", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        for item in m.items where item.action != #selector(NSApplication.terminate(_:)) { item.target = self }
        statusItem.menu = m
    }

    // MARK: Actions

    func load(_ input: String) {
        var text = input.trimmingCharacters(in: .whitespaces)
        if text.isEmpty { return }
        if !text.contains("://") {
            if text.contains(".") && !text.contains(" ") {
                text = "https://" + text
            } else {
                let q = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
                text = "https://www.google.com/search?q=" + q
            }
        }
        guard let url = URL(string: text) else { return }
        urlField.stringValue = url.absoluteString
        webView.load(URLRequest(url: url))
    }

    @objc func urlEntered() { load(urlField.stringValue); panel.makeFirstResponder(webView) }
    @objc func focusURL() {
        if toolbar.isHidden { setToolbar(hidden: false) }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(urlField)
        urlField.currentEditor()?.selectAll(nil)
    }
    @objc func goBack() { webView.goBack() }
    @objc func goForward() { webView.goForward() }
    @objc func reloadPage() { webView.reload() }
    @objc func goHome() { load(homeURL) }

    @objc func toggleToolbar() { setToolbar(hidden: !toolbar.isHidden) }
    func setToolbar(hidden: Bool) {
        toolbar.isHidden = hidden
        defaults.set(hidden, forKey: "toolbarHidden")
    }

    @objc func toggleWindow() {
        if panel.isVisible { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }

    func setOpacity(_ v: Double) {
        let clamped = min(1.0, max(0.25, v))
        panel.alphaValue = CGFloat(clamped)
        defaults.set(clamped, forKey: "opacity")
        if let slider = toolbar.views.compactMap({ $0 as? NSSlider }).first { slider.doubleValue = clamped }
    }
    @objc func opacityChanged(_ sender: NSSlider) { setOpacity(sender.doubleValue) }
    @objc func setOpacityFromMenu(_ sender: NSMenuItem) { setOpacity(sender.representedObject as? Double ?? 1.0) }
    @objc func lessOpaque() { setOpacity(Double(panel.alphaValue) - 0.1) }
    @objc func moreOpaque() { setOpacity(Double(panel.alphaValue) + 0.1) }

    // Closing the window just hides it; quit from the menu-bar icon.
    func windowShouldClose(_ sender: NSWindow) -> Bool { panel.orderOut(nil); return false }

    // MARK: Web delegates

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        if let u = webView.url?.absoluteString {
            urlField.stringValue = u
            defaults.set(u, forKey: "lastURL")
        }
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        panel.title = webView.title?.isEmpty == false ? webView.title! : "FloatBrowser"
        if let u = webView.url?.absoluteString { urlField.stringValue = u; defaults.set(u, forKey: "lastURL") }
    }
    // Links that try to open a new window/tab open in this window instead.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory) // no Dock icon; required to float over other apps' full-screen Spaces
    app.run()
}
