using System.Drawing.Drawing2D;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace FloatBrowser;

public sealed class MainForm : Form
{
    const string HomeUrl = "https://www.youtube.com";
    const string IconFontName = "Segoe MDL2 Assets"; // ships with Windows 10 and 11

    readonly Settings settings = Settings.Load();
    readonly ToolStrip toolbar = new();
    readonly ToolStripTextBox urlBox = new();
    readonly ToolStripButton starButton = new();
    readonly ToolStripDropDownButton bookmarksButton = new();
    readonly ToolStripDropDownButton tabsButton = new();
    readonly TrackBar opacitySlider = new();
    readonly Panel webContainer = new();
    readonly NotifyIcon trayIcon = new();
    readonly ContextMenuStrip trayMenu = new();

    CoreWebView2Environment? environment;
    readonly List<WebView2> tabs = new();
    readonly Dictionary<WebView2, string> pendingUrls = new(); // URL to load once a tab's engine is ready
    int current;
    bool quitting;

    WebView2? CurrentView => tabs.Count > 0 ? tabs[current] : null;

    public MainForm()
    {
        Text = "FloatBrowser";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        FormBorderStyle = FormBorderStyle.SizableToolWindow; // small title bar, like the Mac panel
        TopMost = true;                                      // float above other windows
        ShowInTaskbar = false;                               // controlled from the tray icon instead
        MinimumSize = new Size(220, 140);
        StartPosition = FormStartPosition.Manual;
        AutoScaleMode = AutoScaleMode.Dpi;
        RestoreBounds();

        BuildToolbar();
        webContainer.Dock = DockStyle.Fill;
        Controls.Add(webContainer);
        Controls.Add(toolbar); // added last so it docks above the web area
        BuildTrayIcon();

        Opacity = Math.Clamp(settings.Opacity, 0.25, 1.0);
        if (settings.ToolbarHidden) toolbar.Visible = false;
    }

    protected override async void OnLoad(EventArgs e)
    {
        base.OnLoad(e);
        try
        {
            var dataDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "FloatBrowser", "WebView2");
            environment = await CoreWebView2Environment.CreateAsync(null, dataDir); // keeps you logged in between launches
        }
        catch (Exception ex)
        {
            MessageBox.Show(this,
                "FloatBrowser needs the Microsoft Edge WebView2 Runtime, which comes with Windows 10 and 11.\n\n" +
                "Install it from https://developer.microsoft.com/microsoft-edge/webview2/ and start FloatBrowser again.\n\n" + ex.Message,
                "FloatBrowser", MessageBoxButtons.OK, MessageBoxIcon.Error);
            Quit();
            return;
        }

        var urls = settings.Tabs.Where(u => !string.IsNullOrWhiteSpace(u)).ToList();
        if (urls.Count == 0) urls.Add(HomeUrl);
        foreach (var u in urls) AddTab(u, select: false);
        SelectTab(Math.Clamp(settings.CurrentTab, 0, tabs.Count - 1));
    }

    // Called when FloatBrowser is opened again while it is already running.
    public void ShowFromOutside()
    {
        Show();
        if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal;
        TopMost = true;
        Activate();
    }

    // MARK: Window position

    void RestoreBounds()
    {
        var size = new Size(Math.Max(220, settings.Width), Math.Max(140, settings.Height));
        if (settings.X is int x && settings.Y is int y)
        {
            var rect = new Rectangle(new Point(x, y), size);
            if (Screen.AllScreens.Any(s => s.WorkingArea.IntersectsWith(rect))) { Bounds = rect; return; }
        }
        var area = Screen.PrimaryScreen?.WorkingArea ?? new Rectangle(0, 0, 1280, 720);
        Bounds = new Rectangle(area.Right - size.Width - 20, area.Bottom - size.Height - 20, size.Width, size.Height);
    }

    void SaveBounds()
    {
        if (WindowState != FormWindowState.Normal || !Visible) return;
        settings.X = Left; settings.Y = Top; settings.Width = Width; settings.Height = Height;
        settings.Save();
    }

    protected override void OnResizeEnd(EventArgs e) { base.OnResizeEnd(e); SaveBounds(); } // also fires after a move

    protected override void OnFormClosing(FormClosingEventArgs e)
    {
        // The close button only hides the window; quit from the tray icon.
        if (!quitting && e.CloseReason == CloseReason.UserClosing)
        {
            e.Cancel = true;
            Hide();
            return;
        }
        SaveBounds();
        SaveTabs();
        trayIcon.Visible = false;
        base.OnFormClosing(e);
    }

    void Quit()
    {
        quitting = true;
        Close();
        Application.Exit();
    }

    void ToggleWindow()
    {
        if (Visible) Hide(); else ShowFromOutside();
    }

    // MARK: Toolbar

    ToolStripButton IconButton(string glyph, string tip, Action onClick)
    {
        var b = new ToolStripButton(glyph) { ToolTipText = tip, Font = new Font(IconFontName, 9f), AutoToolTip = false };
        b.Click += (_, _) => onClick();
        return b;
    }

    void BuildToolbar()
    {
        toolbar.GripStyle = ToolStripGripStyle.Hidden;
        toolbar.CanOverflow = false;
        toolbar.Dock = DockStyle.Top;
        toolbar.Padding = new Padding(4, 1, 4, 1);
        toolbar.RenderMode = ToolStripRenderMode.System;

        var back = IconButton("", "Back (Alt+Left)", () => CurrentView?.CoreWebView2?.GoBack());
        var fwd = IconButton("", "Forward (Alt+Right)", () => CurrentView?.CoreWebView2?.GoForward());
        var reload = IconButton("", "Reload (Ctrl+R)", () => CurrentView?.CoreWebView2?.Reload());

        urlBox.AutoSize = false;
        urlBox.BorderStyle = BorderStyle.FixedSingle;
        urlBox.Font = new Font("Segoe UI", 9f);
        urlBox.ToolTipText = "Enter address or search (Ctrl+L)";
        urlBox.KeyDown += (_, e) =>
        {
            if (e.KeyCode == Keys.Enter)
            {
                e.SuppressKeyPress = true;
                Go(urlBox.Text);
                CurrentView?.Focus();
            }
            else if (e.KeyCode == Keys.Escape)
            {
                e.SuppressKeyPress = true;
                UpdateChrome(force: true);
                CurrentView?.Focus();
            }
        };
        urlBox.GotFocus += (_, _) => BeginInvoke(urlBox.SelectAll);

        starButton.Font = new Font(IconFontName, 9f);
        starButton.Text = "";
        starButton.ToolTipText = "Bookmark this page (Ctrl+D)";
        starButton.AutoToolTip = false;
        starButton.Click += (_, _) => ToggleBookmark();

        bookmarksButton.Font = new Font(IconFontName, 9f);
        bookmarksButton.Text = "";
        bookmarksButton.ShowDropDownArrow = false;
        bookmarksButton.ToolTipText = "Bookmarks (Shift-click a bookmark to delete it)";
        bookmarksButton.AutoToolTip = false;
        bookmarksButton.DropDownOpening += (_, _) => RebuildBookmarksMenu(bookmarksButton.DropDownItems, includeToggle: true);
        bookmarksButton.DropDownItems.Add("(loading)");

        tabsButton.Image = DrawTabsIcon();
        tabsButton.DisplayStyle = ToolStripItemDisplayStyle.ImageAndText;
        tabsButton.Font = new Font("Segoe UI", 8f, FontStyle.Bold);
        tabsButton.ShowDropDownArrow = false;
        tabsButton.ToolTipText = "Tabs (Ctrl+T new, Ctrl+W close, Shift-click a tab to close it)";
        tabsButton.AutoToolTip = false;
        tabsButton.DropDownOpening += (_, _) => RebuildTabsMenu();
        tabsButton.DropDownItems.Add("(loading)");

        opacitySlider.Minimum = 25;
        opacitySlider.Maximum = 100;
        opacitySlider.TickStyle = TickStyle.None;
        opacitySlider.AutoSize = false;
        opacitySlider.Size = new Size(70, 22);
        opacitySlider.Value = (int)Math.Round(Math.Clamp(settings.Opacity, 0.25, 1.0) * 100);
        opacitySlider.ValueChanged += (_, _) => SetOpacity(opacitySlider.Value / 100.0);
        var sliderHost = new ToolStripControlHost(opacitySlider) { ToolTipText = "Opacity", AutoSize = false, Size = new Size(74, 22) };

        var hide = IconButton("", "Hide toolbar (Ctrl+Shift+T)", ToggleToolbar);

        toolbar.Items.AddRange(new ToolStripItem[] { back, fwd, reload, urlBox, starButton, bookmarksButton, tabsButton, sliderHost, hide });
        toolbar.SizeChanged += (_, _) => LayoutAddressBar();
        toolbar.HandleCreated += (_, _) => { opacitySlider.BackColor = toolbar.BackColor; LayoutAddressBar(); };
    }

    // The address bar takes whatever width the other toolbar items leave.
    void LayoutAddressBar()
    {
        int used = toolbar.Padding.Horizontal + 6;
        foreach (ToolStripItem item in toolbar.Items)
            if (item != urlBox) used += item.Width + item.Margin.Horizontal;
        urlBox.Width = Math.Max(60, toolbar.DisplayRectangle.Width - used - urlBox.Margin.Horizontal);
    }

    static Bitmap DrawTabsIcon()
    {
        var bmp = new Bitmap(16, 16);
        using var g = Graphics.FromImage(bmp);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using var pen = new Pen(SystemColors.ControlText, 1.4f);
        g.DrawRectangle(pen, 5, 2, 9, 9);
        g.FillRectangle(SystemBrushes.Control, 2, 5, 9, 9);
        g.DrawRectangle(pen, 2, 5, 9, 9);
        return bmp;
    }

    void ToggleToolbar() => SetToolbarHidden(toolbar.Visible);

    void SetToolbarHidden(bool hidden)
    {
        toolbar.Visible = !hidden;
        settings.ToolbarHidden = hidden;
        settings.Save();
        if (!hidden) LayoutAddressBar();
    }

    void SetOpacity(double value)
    {
        value = Math.Clamp(value, 0.25, 1.0);
        Opacity = value;
        settings.Opacity = value;
        settings.Save();
        int v = (int)Math.Round(value * 100);
        if (opacitySlider.Value != v) opacitySlider.Value = v;
    }

    void FocusAddressBar()
    {
        if (!toolbar.Visible) SetToolbarHidden(false);
        ShowFromOutside();
        urlBox.Focus();
        urlBox.SelectAll();
    }

    // MARK: Tray icon

    void BuildTrayIcon()
    {
        trayIcon.Icon = Icon;
        trayIcon.Text = "FloatBrowser";
        trayIcon.ContextMenuStrip = trayMenu;
        trayIcon.MouseClick += (_, e) => { if (e.Button == MouseButtons.Left) ToggleWindow(); };
        trayMenu.Opening += (_, _) => RebuildTrayMenu();
        trayMenu.Items.Add("(loading)");
        trayIcon.Visible = true;
    }

    void RebuildTrayMenu()
    {
        var items = trayMenu.Items;
        items.Clear();
        items.Add("Show / Hide Window", null, (_, _) => ToggleWindow());
        items.Add("Show / Hide Toolbar", null, (_, _) => ToggleToolbar());
        items.Add("New Tab", null, (_, _) => NewTab());
        items.Add(new ToolStripSeparator());
        foreach (var pct in new[] { 100, 80, 60, 40 })
        {
            var item = new ToolStripMenuItem($"Opacity {pct}%", null, (_, _) => SetOpacity(pct / 100.0))
            {
                Checked = (int)Math.Round(Opacity * 100) == pct
            };
            items.Add(item);
        }
        items.Add(new ToolStripSeparator());
        var bookmarks = new ToolStripMenuItem("Bookmarks");
        RebuildBookmarksMenu(bookmarks.DropDownItems, includeToggle: false);
        items.Add(bookmarks);
        items.Add("Go to YouTube", null, (_, _) => { Go(HomeUrl); ShowFromOutside(); });
        items.Add(new ToolStripSeparator());
        items.Add("Quit FloatBrowser", null, (_, _) => Quit());
    }

    // MARK: Tabs

    WebView2 AddTab(string? url, bool select = true)
    {
        var wv = new WebView2 { Dock = DockStyle.Fill, Visible = false };
        webContainer.Controls.Add(wv);
        tabs.Add(wv);
        if (!string.IsNullOrWhiteSpace(url) && MakeUrl(url) is string u) pendingUrls[wv] = u;
        _ = InitTabAsync(wv);
        if (select) SelectTab(tabs.Count - 1); else UpdateChrome();
        SaveTabs();
        return wv;
    }

    async Task InitTabAsync(WebView2 wv)
    {
        try
        {
            await wv.EnsureCoreWebView2Async(environment);
        }
        catch (Exception) { return; } // the tab was closed before it finished loading

        var core = wv.CoreWebView2;
        core.Settings.IsStatusBarEnabled = true;
        core.DocumentTitleChanged += (_, _) => { if (wv == CurrentView) UpdateChrome(); };
        core.SourceChanged += (_, _) => { if (wv == CurrentView) UpdateChrome(); SaveTabs(); };
        core.NavigationCompleted += (_, _) => { if (wv == CurrentView) UpdateChrome(); SaveTabs(); };
        core.HistoryChanged += (_, _) => { if (wv == CurrentView) UpdateChrome(); };

        // Links that try to open a new window or tab open in this tab. Ctrl-click opens a new tab instead.
        core.NewWindowRequested += (_, e) =>
        {
            e.Handled = true;
            if (ModifierKeys.HasFlag(Keys.Control))
            {
                AddTab(e.Uri, select: false);
            }
            else
            {
                core.Navigate(e.Uri);
            }
        };
        // Full-screen videos fill the small window instead of the screen: WebView2 does this by default,
        // because the host window decides whether to go full screen and FloatBrowser never does.

        if (pendingUrls.Remove(wv, out var url)) core.Navigate(url);
    }

    void SelectTab(int i)
    {
        if (i < 0 || i >= tabs.Count) return;
        current = i;
        for (int j = 0; j < tabs.Count; j++) tabs[j].Visible = j == i;
        UpdateChrome(force: true);
        SaveTabs();
    }

    void CloseTab(int i)
    {
        if (i < 0 || i >= tabs.Count) return;
        if (tabs.Count == 1) { Hide(); return; } // last tab: just hide the window
        var wv = tabs[i];
        tabs.RemoveAt(i);
        pendingUrls.Remove(wv);
        webContainer.Controls.Remove(wv);
        wv.Dispose(); // also stops any playing media
        if (current >= tabs.Count || current > i) current = Math.Max(0, current - 1);
        SelectTab(current);
    }

    void NewTab()
    {
        AddTab(null);
        FocusAddressBar();
    }

    void NextTab() { if (tabs.Count > 0) SelectTab((current + 1) % tabs.Count); }
    void PreviousTab() { if (tabs.Count > 0) SelectTab((current - 1 + tabs.Count) % tabs.Count); }

    string TabUrl(WebView2 wv)
    {
        var src = wv.CoreWebView2?.Source;
        if (!string.IsNullOrEmpty(src) && src != "about:blank") return src;
        return pendingUrls.TryGetValue(wv, out var p) ? p : "";
    }

    string TabTitle(WebView2 wv)
    {
        var t = wv.CoreWebView2?.DocumentTitle;
        if (!string.IsNullOrWhiteSpace(t)) return t;
        if (Uri.TryCreate(TabUrl(wv), UriKind.Absolute, out var uri) && !string.IsNullOrEmpty(uri.Host)) return uri.Host;
        return "New Tab";
    }

    static string Shorten(string s, int max) => s.Length <= max ? s : s[..(max - 1)] + "…";

    void RebuildTabsMenu()
    {
        var items = tabsButton.DropDownItems;
        items.Clear();
        items.Add(new ToolStripMenuItem("New Tab", null, (_, _) => NewTab()) { ShortcutKeyDisplayString = "Ctrl+T" });
        items.Add(new ToolStripSeparator());
        for (int i = 0; i < tabs.Count; i++)
        {
            int index = i;
            var item = new ToolStripMenuItem(Shorten(TabTitle(tabs[i]), 50)) { Checked = i == current, ToolTipText = TabUrl(tabs[i]) };
            item.Click += (_, _) =>
            {
                if (ModifierKeys.HasFlag(Keys.Shift)) CloseTab(index); else SelectTab(index);
            };
            items.Add(item);
        }
        items.Add(new ToolStripSeparator());
        items.Add(new ToolStripMenuItem("Close Tab", null, (_, _) => CloseTab(current)) { ShortcutKeyDisplayString = "Ctrl+W" });
    }

    void SaveTabs()
    {
        settings.Tabs = tabs.Select(TabUrl).Where(u => !string.IsNullOrEmpty(u)).ToList();
        settings.CurrentTab = current;
        settings.Save();
    }

    // Refresh the address bar, title, star and tab count for the current tab.
    void UpdateChrome(bool force = false)
    {
        var wv = CurrentView;
        tabsButton.Text = tabs.Count.ToString();
        if (wv == null) return;
        var url = TabUrl(wv);
        if (force || !urlBox.Focused) urlBox.Text = url;
        var title = wv.CoreWebView2?.DocumentTitle;
        Text = string.IsNullOrWhiteSpace(title) ? "FloatBrowser" : title;
        bool saved = settings.Bookmarks.Any(b => b.Url == url);
        starButton.Text = saved ? "" : "";
        starButton.ForeColor = saved ? Color.Goldenrod : SystemColors.ControlText;
        LayoutAddressBar();
    }

    // MARK: Bookmarks

    void ToggleBookmark()
    {
        var wv = CurrentView;
        if (wv == null) return;
        var url = TabUrl(wv);
        if (string.IsNullOrEmpty(url)) return;
        int i = settings.Bookmarks.FindIndex(b => b.Url == url);
        if (i >= 0) settings.Bookmarks.RemoveAt(i);
        else settings.Bookmarks.Add(new Bookmark { Title = TabTitle(wv), Url = url });
        settings.Save();
        UpdateChrome();
    }

    void RebuildBookmarksMenu(ToolStripItemCollection items, bool includeToggle)
    {
        items.Clear();
        if (includeToggle)
        {
            var url = CurrentView != null ? TabUrl(CurrentView) : "";
            bool saved = settings.Bookmarks.Any(b => b.Url == url);
            items.Add(new ToolStripMenuItem(saved ? "Remove This Page" : "Bookmark This Page", null, (_, _) => ToggleBookmark()) { ShortcutKeyDisplayString = "Ctrl+D" });
            items.Add(new ToolStripSeparator());
        }
        if (settings.Bookmarks.Count == 0)
        {
            items.Add(new ToolStripMenuItem("No bookmarks yet") { Enabled = false });
            return;
        }
        foreach (var b in settings.Bookmarks.ToList())
        {
            var item = new ToolStripMenuItem(Shorten(b.Title, 50)) { ToolTipText = b.Url };
            item.Click += (_, _) =>
            {
                var mods = ModifierKeys;
                if (mods.HasFlag(Keys.Shift))
                {
                    settings.Bookmarks.RemoveAll(x => x.Url == b.Url);
                    settings.Save();
                    UpdateChrome();
                    return;
                }
                if (mods.HasFlag(Keys.Control)) AddTab(b.Url, select: false); else Go(b.Url);
                ShowFromOutside();
            };
            items.Add(item);
        }
    }

    // MARK: Navigation

    static string? MakeUrl(string input)
    {
        var text = input.Trim();
        if (text.Length == 0) return null;
        if (!text.Contains("://"))
        {
            if (text.Contains('.') && !text.Contains(' ')) text = "https://" + text;
            else text = "https://www.google.com/search?q=" + Uri.EscapeDataString(text);
        }
        return Uri.TryCreate(text, UriKind.Absolute, out var uri) ? uri.AbsoluteUri : null;
    }

    void Go(string input)
    {
        var wv = CurrentView;
        if (wv == null || MakeUrl(input) is not string url) return;
        urlBox.Text = url;
        if (wv.CoreWebView2 != null) wv.CoreWebView2.Navigate(url);
        else pendingUrls[wv] = url;
    }

    // MARK: Keyboard shortcuts
    // These also work while the web page has focus: WebView2 passes Ctrl/Alt key combinations to the form first.

    protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
    {
        var core = CurrentView?.CoreWebView2;
        switch (keyData)
        {
            case Keys.Control | Keys.L: FocusAddressBar(); return true;
            case Keys.Control | Keys.R:
            case Keys.F5: core?.Reload(); return true;
            case Keys.Alt | Keys.Left:
            case Keys.Control | Keys.OemOpenBrackets: core?.GoBack(); return true;
            case Keys.Alt | Keys.Right:
            case Keys.Control | Keys.OemCloseBrackets: core?.GoForward(); return true;
            case Keys.Control | Keys.T: NewTab(); return true;
            case Keys.Control | Keys.W: CloseTab(current); return true;
            case Keys.Control | Keys.Tab:
            case Keys.Control | Keys.PageDown: NextTab(); return true;
            case Keys.Control | Keys.Shift | Keys.Tab:
            case Keys.Control | Keys.PageUp: PreviousTab(); return true;
            case Keys.Control | Keys.D: ToggleBookmark(); return true;
            case Keys.Control | Keys.Shift | Keys.T: ToggleToolbar(); return true;
            case Keys.Control | Keys.OemMinus: SetOpacity(Opacity - 0.1); return true;
            case Keys.Control | Keys.Oemplus: SetOpacity(Opacity + 0.1); return true;
            case Keys.Control | Keys.H: Hide(); return true;
            case Keys.Control | Keys.Q: Quit(); return true;
        }
        return base.ProcessCmdKey(ref msg, keyData);
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            trayIcon.Dispose();
            trayMenu.Dispose();
        }
        base.Dispose(disposing);
    }
}
