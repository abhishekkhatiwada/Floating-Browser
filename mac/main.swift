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

struct Bookmark: Codable, Equatable {
    var title: String
    var url: String
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, NSTextFieldDelegate {
    var panel: FloatPanel!
    var urlField: NSTextField!
    var toolbar: NSStackView!
    var webContainer: NSView!
    var tabButton: NSButton!
    var starButton: NSButton!
    var statusItem: NSStatusItem!
    var statusBookmarksItem: NSMenuItem!
    let defaults = UserDefaults.standard
    let homeURL = "https://www.youtube.com"

    // Tabs
    var tabs: [WKWebView] = []
    var current = 0
    var webView: WKWebView { tabs[current] }
    lazy var webConfig: WKWebViewConfiguration = {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()          // keeps you logged in between launches
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsAirPlayForMediaPlayback = true
        config.preferences.isElementFullscreenEnabled = false // video stays inside the small window
        return config
    }()

    // Bookmarks
    var bookmarks: [Bookmark] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadBookmarks()
        buildMenu()
        buildPanel()
        buildStatusItem()

        // Restore tabs (falls back to the single page saved by older versions).
        var urls = defaults.stringArray(forKey: "tabs") ?? []
        if urls.isEmpty { urls = [defaults.string(forKey: "lastURL") ?? homeURL] }
        for u in urls { addTab(u, select: false) }
        selectTab(min(max(0, defaults.integer(forKey: "currentTab")), tabs.count - 1))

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

        starButton = button("star", #selector(toggleBookmark))
        starButton.toolTip = "Bookmark this page (⌘D)"
        let bookmarksButton = button("book", #selector(showBookmarksMenu(_:)))
        bookmarksButton.toolTip = "Bookmarks (⌥-click a bookmark to delete it)"
        tabButton = button("square.on.square", #selector(showTabsMenu(_:)))
        tabButton.imagePosition = .imageLeading
        tabButton.font = .systemFont(ofSize: 10, weight: .semibold)
        tabButton.toolTip = "Tabs (⌘T new, ⌘W close)"

        let slider = NSSlider(value: defaults.object(forKey: "opacity") as? Double ?? 1.0,
                              minValue: 0.25, maxValue: 1.0, target: self, action: #selector(opacityChanged(_:)))
        slider.controlSize = .mini
        slider.toolTip = "Opacity"
        slider.widthAnchor.constraint(equalToConstant: 60).isActive = true
        let hide = button("rectangle.compress.vertical", #selector(toggleToolbar))
        hide.toolTip = "Hide toolbar (⌘⇧T)"

        toolbar = NSStackView(views: [back, fwd, reload, urlField, starButton, bookmarksButton, tabButton, slider, hide])
        toolbar.orientation = .horizontal
        toolbar.spacing = 4
        toolbar.edgeInsets = NSEdgeInsets(top: 3, left: 6, bottom: 3, right: 6)

        // Holds one web view per tab; only the current one is visible.
        webContainer = NSView()

        let stack = NSStackView(views: [toolbar, webContainer])
        stack.orientation = .vertical
        stack.spacing = 0
        stack.alignment = .leading
        toolbar.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        webContainer.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        webContainer.setContentHuggingPriority(.defaultLow, for: .vertical)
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
        view.addItem(withTitle: "Hide Window", action: #selector(toggleWindow), keyEquivalent: "h")
        view.addItem(withTitle: "Add / Remove Bookmark", action: #selector(toggleBookmark), keyEquivalent: "d")
        viewItem.submenu = view

        let tabsItem = NSMenuItem(); main.addItem(tabsItem)
        let tabsMenu = NSMenu(title: "Tabs")
        tabsMenu.addItem(withTitle: "New Tab", action: #selector(newTab), keyEquivalent: "t")
        tabsMenu.addItem(withTitle: "Close Tab", action: #selector(closeCurrentTab), keyEquivalent: "w")
        tabsMenu.addItem(withTitle: "Next Tab", action: #selector(nextTab), keyEquivalent: "}")
        tabsMenu.addItem(withTitle: "Previous Tab", action: #selector(previousTab), keyEquivalent: "{")
        let ctrlTab = NSMenuItem(title: "Next Tab", action: #selector(nextTab), keyEquivalent: "\t")
        ctrlTab.keyEquivalentModifierMask = [.control]
        ctrlTab.isAlternate = false
        ctrlTab.isHidden = true
        ctrlTab.allowsKeyEquivalentWhenHidden = true
        tabsMenu.addItem(ctrlTab)
        tabsItem.submenu = tabsMenu

        NSApp.mainMenu = main
    }

    func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "pip", accessibilityDescription: "FloatBrowser")
        let m = NSMenu()
        m.addItem(withTitle: "Show / Hide Window", action: #selector(toggleWindow), keyEquivalent: "")
        m.addItem(withTitle: "Show / Hide Toolbar", action: #selector(toggleToolbar), keyEquivalent: "")
        m.addItem(withTitle: "New Tab", action: #selector(newTab), keyEquivalent: "")
        m.addItem(.separator())
        for (title, value) in [("Opacity 100%", 1.0), ("Opacity 80%", 0.8), ("Opacity 60%", 0.6), ("Opacity 40%", 0.4)] {
            let item = NSMenuItem(title: title, action: #selector(setOpacityFromMenu(_:)), keyEquivalent: "")
            item.representedObject = value
            item.target = self
            m.addItem(item)
        }
        m.addItem(.separator())
        statusBookmarksItem = NSMenuItem(title: "Bookmarks", action: nil, keyEquivalent: "")
        m.addItem(statusBookmarksItem)
        m.addItem(withTitle: "Go to YouTube", action: #selector(goHome), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: "Quit FloatBrowser", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        for item in m.items where item.action != #selector(NSApplication.terminate(_:)) { item.target = self }
        statusItem.menu = m
        rebuildStatusBookmarks()
    }

    // MARK: Tabs

    @discardableResult
    func addTab(_ url: String?, select: Bool = true) -> WKWebView {
        let wv = WKWebView(frame: webContainer.bounds, configuration: webConfig)
        wv.navigationDelegate = self
        wv.uiDelegate = self
        wv.allowsBackForwardNavigationGestures = true
        wv.allowsMagnification = true
        wv.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        wv.autoresizingMask = [.width, .height]
        wv.isHidden = true
        webContainer.addSubview(wv)
        tabs.append(wv)
        if let url, let u = makeURL(url) { wv.load(URLRequest(url: u)) }
        if select { selectTab(tabs.count - 1) }
        saveTabs()
        return wv
    }

    func selectTab(_ i: Int) {
        guard tabs.indices.contains(i) else { return }
        current = i
        for (j, wv) in tabs.enumerated() { wv.isHidden = j != i }
        updateChrome()
        saveTabs()
    }

    func closeTab(_ i: Int) {
        guard tabs.indices.contains(i) else { return }
        if tabs.count == 1 { panel.orderOut(nil); return } // last tab: just hide the window
        let wv = tabs.remove(at: i)
        wv.stopLoading()
        wv.loadHTMLString("", baseURL: nil) // stop any playing media
        wv.removeFromSuperview()
        if current >= tabs.count || current > i { current = max(0, current - 1) }
        selectTab(current)
    }

    @objc func newTab() {
        addTab(nil)
        panel.orderFrontRegardless()
        focusURL()
    }
    @objc func closeCurrentTab() { closeTab(current) }
    @objc func nextTab() { selectTab((current + 1) % tabs.count) }
    @objc func previousTab() { selectTab((current - 1 + tabs.count) % tabs.count) }
    @objc func selectTabFromMenu(_ sender: NSMenuItem) { selectTab(sender.tag) }
    @objc func closeTabFromMenu(_ sender: NSMenuItem) { closeTab(sender.tag) }

    func tabTitle(_ wv: WKWebView) -> String {
        if let t = wv.title, !t.isEmpty { return t }
        if let h = wv.url?.host { return h }
        return "New Tab"
    }

    @objc func showTabsMenu(_ sender: NSButton) {
        let m = NSMenu()
        m.autoenablesItems = false
        m.addItem(withTitle: "New Tab", action: #selector(newTab), keyEquivalent: "t").target = self
        m.addItem(.separator())
        for (i, wv) in tabs.enumerated() {
            let item = NSMenuItem(title: String(tabTitle(wv).prefix(50)), action: #selector(selectTabFromMenu(_:)), keyEquivalent: "")
            item.tag = i
            item.target = self
            item.state = i == current ? .on : .off
            m.addItem(item)
            // Hold ⌥ to turn each entry into "Close".
            let close = NSMenuItem(title: "Close “\(String(tabTitle(wv).prefix(40)))”", action: #selector(closeTabFromMenu(_:)), keyEquivalent: "")
            close.tag = i
            close.target = self
            close.isAlternate = true
            close.keyEquivalentModifierMask = [.option]
            m.addItem(close)
        }
        m.addItem(.separator())
        m.addItem(withTitle: "Close Tab", action: #selector(closeCurrentTab), keyEquivalent: "w").target = self
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 2), in: sender)
    }

    func saveTabs() {
        let urls = tabs.map { $0.url?.absoluteString ?? "" }.filter { !$0.isEmpty }
        defaults.set(urls, forKey: "tabs")
        defaults.set(current, forKey: "currentTab")
    }

    // Refresh address bar, title, star and tab count for the current tab.
    func updateChrome() {
        guard !tabs.isEmpty else { return }
        let u = webView.url?.absoluteString ?? ""
        if panel.firstResponder != urlField.currentEditor() { urlField.stringValue = u }
        panel.title = webView.title?.isEmpty == false ? webView.title! : "FloatBrowser"
        let saved = bookmarks.contains { $0.url == u }
        starButton.image = NSImage(systemSymbolName: saved ? "star.fill" : "star", accessibilityDescription: nil)
        starButton.contentTintColor = saved ? .systemYellow : nil
        tabButton.title = "\(tabs.count)"
        if !u.isEmpty { defaults.set(u, forKey: "lastURL") }
    }

    // MARK: Bookmarks

    func loadBookmarks() {
        if let data = defaults.data(forKey: "bookmarks"),
           let list = try? JSONDecoder().decode([Bookmark].self, from: data) { bookmarks = list }
    }

    func saveBookmarks() {
        defaults.set(try? JSONEncoder().encode(bookmarks), forKey: "bookmarks")
        rebuildStatusBookmarks()
        updateChrome()
    }

    @objc func toggleBookmark() {
        guard let u = webView.url?.absoluteString, !u.isEmpty else { return }
        if let i = bookmarks.firstIndex(where: { $0.url == u }) {
            bookmarks.remove(at: i)
        } else {
            bookmarks.append(Bookmark(title: tabTitle(webView), url: u))
        }
        saveBookmarks()
    }

    @objc func openBookmark(_ sender: NSMenuItem) {
        guard let b = sender.representedObject as? String else { return }
        if NSEvent.modifierFlags.contains(.command) { addTab(b) } else { load(b) }
        panel.orderFrontRegardless()
    }

    @objc func deleteBookmark(_ sender: NSMenuItem) {
        guard let u = sender.representedObject as? String else { return }
        bookmarks.removeAll { $0.url == u }
        saveBookmarks()
    }

    func bookmarkItems() -> [NSMenuItem] {
        if bookmarks.isEmpty {
            let empty = NSMenuItem(title: "No bookmarks yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            return [empty]
        }
        var items: [NSMenuItem] = []
        for b in bookmarks {
            let item = NSMenuItem(title: String(b.title.prefix(50)), action: #selector(openBookmark(_:)), keyEquivalent: "")
            item.representedObject = b.url
            item.target = self
            item.toolTip = b.url
            items.append(item)
            // Hold ⌥ to turn each entry into "Delete".
            let del = NSMenuItem(title: "Delete “\(String(b.title.prefix(40)))”", action: #selector(deleteBookmark(_:)), keyEquivalent: "")
            del.representedObject = b.url
            del.target = self
            del.isAlternate = true
            del.keyEquivalentModifierMask = [.option]
            items.append(del)
        }
        return items
    }

    @objc func showBookmarksMenu(_ sender: NSButton) {
        let m = NSMenu()
        let saved = bookmarks.contains { $0.url == webView.url?.absoluteString }
        m.addItem(withTitle: saved ? "Remove This Page" : "Bookmark This Page", action: #selector(toggleBookmark), keyEquivalent: "d").target = self
        m.addItem(.separator())
        bookmarkItems().forEach(m.addItem)
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 2), in: sender)
    }

    func rebuildStatusBookmarks() {
        let sub = NSMenu()
        bookmarkItems().forEach(sub.addItem)
        statusBookmarksItem?.submenu = sub
    }

    // MARK: Actions

    func makeURL(_ input: String) -> URL? {
        var text = input.trimmingCharacters(in: .whitespaces)
        if text.isEmpty { return nil }
        if !text.contains("://") {
            if text.contains(".") && !text.contains(" ") {
                text = "https://" + text
            } else {
                let q = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
                text = "https://www.google.com/search?q=" + q
            }
        }
        return URL(string: text)
    }

    func load(_ input: String) {
        guard let url = makeURL(input) else { return }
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
    @objc func goHome() { load(homeURL); panel.orderFrontRegardless() }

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

    // Launching the app again (Spotlight, Finder, `open`) while it is running brings the hidden window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel.orderFrontRegardless()
        return false
    }

    // MARK: Web delegates

    func webView(_ wv: WKWebView, didCommit navigation: WKNavigation!) {
        if wv === webView { updateChrome() }
        saveTabs()
    }
    func webView(_ wv: WKWebView, didFinish navigation: WKNavigation!) {
        if wv === webView { updateChrome() }
        saveTabs()
    }
    // ⌘-click a link to open it in a new tab.
    func webView(_ wv: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        if navigationAction.navigationType == .linkActivated,
           navigationAction.modifierFlags.contains(.command),
           let u = navigationAction.request.url {
            addTab(u.absoluteString, select: false)
            updateChrome()
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
    // Links that try to open a new window/tab open in this tab (or a new tab with ⌘).
    func webView(_ wv: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            if navigationAction.modifierFlags.contains(.command), let u = navigationAction.request.url {
                addTab(u.absoluteString, select: false)
                updateChrome()
            } else {
                wv.load(navigationAction.request)
            }
        }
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
