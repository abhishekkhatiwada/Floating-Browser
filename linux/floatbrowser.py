#!/usr/bin/env python3
"""FloatBrowser for Linux: a small always-on-top browser (GTK 3 + WebKitGTK)."""

import importlib
import json
import os
import sys
from pathlib import Path
from urllib.parse import quote, urlparse

# GNOME on Wayland does not let apps keep their own window on top, so run through XWayland
# unless the user opts out with FLOATBROWSER_WAYLAND=1.
if os.environ.get("FLOATBROWSER_WAYLAND") != "1":
    os.environ.setdefault("GDK_BACKEND", "x11")

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
try:
    gi.require_version("WebKit2", "4.1")
except ValueError:
    gi.require_version("WebKit2", "4.0")
from gi.repository import Gdk, Gio, GLib, Gtk, WebKit2  # noqa: E402

# The tray icon is optional: it needs libayatana-appindicator (or the older libappindicator).
AppIndicator = None
for _name in ("AyatanaAppIndicator3", "AppIndicator3"):
    try:
        gi.require_version(_name, "0.1")
        AppIndicator = importlib.import_module("gi.repository." + _name)
        break
    except (ValueError, ImportError):
        continue

APP_ID = "local.floatbrowser"
HOME_URL = "https://www.youtube.com"
CONFIG_DIR = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "floatbrowser"
DATA_DIR = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "floatbrowser"
CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "floatbrowser"
SETTINGS_FILE = CONFIG_DIR / "settings.json"
ICON_FILE = Path(__file__).resolve().parent / "floatbrowser.png"


def make_url(text):
    text = text.strip()
    if not text:
        return None
    if "://" not in text:
        if "." in text and " " not in text:
            text = "https://" + text
        else:
            text = "https://www.google.com/search?q=" + quote(text)
    return text


def shorten(s, n):
    return s if len(s) <= n else s[: n - 1] + "…"


class Settings:
    """Everything remembered between launches. Website logins are kept by WebKit in DATA_DIR."""

    def __init__(self):
        self.data = {
            "x": None, "y": None, "width": 480, "height": 300,
            "opacity": 1.0, "toolbar_hidden": False,
            "tabs": [], "current_tab": 0, "bookmarks": [],
        }
        try:
            self.data.update(json.loads(SETTINGS_FILE.read_text()))
        except (OSError, ValueError):
            pass

    def __getitem__(self, k):
        return self.data[k]

    def __setitem__(self, k, v):
        self.data[k] = v

    def save(self):
        try:
            CONFIG_DIR.mkdir(parents=True, exist_ok=True)
            tmp = SETTINGS_FILE.with_suffix(".tmp")
            tmp.write_text(json.dumps(self.data, indent=2))
            tmp.replace(SETTINGS_FILE)
        except OSError:
            pass


class FloatBrowser(Gtk.Application):
    def __init__(self):
        super().__init__(application_id=APP_ID, flags=Gio.ApplicationFlags.FLAGS_NONE)
        self.settings = Settings()
        self.window = None
        self.tabs = []
        self.current = 0
        self.indicator = None
        self.restoring = False

    # ---------- Startup ----------

    def do_activate(self):
        # Opening FloatBrowser again while it runs just shows the existing window.
        if self.window:
            self.show_window()
            return
        self.build_web_context()
        self.build_window()
        self.build_tray()

        urls = [u for u in self.settings["tabs"] if u] or [HOME_URL]
        self.restoring = True
        for u in urls:
            self.add_tab(u, select=False)
        self.restoring = False
        self.select_tab(min(max(0, self.settings["current_tab"]), len(self.tabs) - 1))

        self.window.show_all()
        self.set_toolbar_hidden(self.settings["toolbar_hidden"])
        self.apply_window_hints()
        self.hold()  # keep running while the window is hidden

    def build_web_context(self):
        for d in (DATA_DIR, CACHE_DIR):
            d.mkdir(parents=True, exist_ok=True)
        manager = WebKit2.WebsiteDataManager(
            base_data_directory=str(DATA_DIR), base_cache_directory=str(CACHE_DIR))
        self.context = WebKit2.WebContext.new_with_website_data_manager(manager)
        # Keeps you logged in between launches.
        self.context.get_cookie_manager().set_persistent_storage(
            str(DATA_DIR / "cookies.sqlite"), WebKit2.CookiePersistentStorage.SQLITE)

    # ---------- Window ----------

    def build_window(self):
        w = Gtk.ApplicationWindow(application=self, title="FloatBrowser")
        self.window = w
        if ICON_FILE.exists():
            w.set_icon_from_file(str(ICON_FILE))
        w.set_size_request(220, 140)
        w.set_default_size(max(220, self.settings["width"]), max(140, self.settings["height"]))
        self.restore_position()

        w.connect("delete-event", self.on_delete)        # close button hides the window (quits if there is no tray icon)
        w.connect("configure-event", self.on_configure)  # remember size and position
        w.connect("key-press-event", self.on_key)
        w.connect("map-event", lambda *_: self.apply_window_hints())

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        w.add(box)
        self.toolbar = self.build_toolbar()
        box.pack_start(self.toolbar, False, False, 0)
        self.stack = Gtk.Stack()
        box.pack_start(self.stack, True, True, 0)

        self.window.set_opacity(min(1.0, max(0.25, self.settings["opacity"])))

    def apply_window_hints(self):
        # Float above other windows, and show on every workspace.
        self.window.set_keep_above(True)
        self.window.stick()
        self.window.set_skip_taskbar_hint(self.indicator is not None)

    def restore_position(self):
        x, y = self.settings["x"], self.settings["y"]
        if x is not None and y is not None:
            self.window.move(x, y)
            return
        display = Gdk.Display.get_default()
        monitor = display.get_primary_monitor() or display.get_monitor(0)
        if monitor:
            area = monitor.get_workarea()
            w, h = self.settings["width"], self.settings["height"]
            self.window.move(area.x + area.width - w - 20, area.y + area.height - h - 20)

    def on_configure(self, win, _event):
        x, y = win.get_position()
        w, h = win.get_size()
        self.settings.data.update(x=x, y=y, width=w, height=h)
        if getattr(self, "_save_pending", False):
            return False
        self._save_pending = True

        def flush():
            self._save_pending = False
            self.settings.save()
            return False
        GLib.timeout_add(500, flush)
        return False

    def on_delete(self, *_):
        if self.indicator is None:  # no tray icon to bring it back from: quit instead
            self.quit_app()
            return False
        self.window.hide()
        return True

    def show_window(self):
        self.window.show()
        self.window.deiconify()
        self.apply_window_hints()
        self.window.present()

    def toggle_window(self, *_):
        if self.window.get_visible():
            self.window.hide()
        else:
            self.show_window()

    def quit_app(self, *_):
        self.save_tabs()
        self.settings.save()
        self.release()
        self.quit()

    # ---------- Toolbar ----------

    def icon_button(self, icon, tip, callback):
        b = Gtk.Button.new_from_icon_name(icon, Gtk.IconSize.SMALL_TOOLBAR)
        b.set_relief(Gtk.ReliefStyle.NONE)
        b.set_tooltip_text(tip)
        b.set_can_focus(False)
        b.connect("clicked", lambda *_: callback())
        return b

    def build_toolbar(self):
        bar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=2)
        bar.set_border_width(2)

        bar.pack_start(self.icon_button("go-previous-symbolic", "Back (Alt+Left)", lambda: self.view and self.view.go_back()), False, False, 0)
        bar.pack_start(self.icon_button("go-next-symbolic", "Forward (Alt+Right)", lambda: self.view and self.view.go_forward()), False, False, 0)
        bar.pack_start(self.icon_button("view-refresh-symbolic", "Reload (Ctrl+R)", lambda: self.view and self.view.reload()), False, False, 0)

        self.url_entry = Gtk.Entry()
        self.url_entry.set_placeholder_text("Enter address or search")
        self.url_entry.set_width_chars(8)
        self.url_entry.connect("activate", self.on_url_entered)
        bar.pack_start(self.url_entry, True, True, 0)

        self.star_button = self.icon_button("non-starred-symbolic", "Bookmark this page (Ctrl+D)", self.toggle_bookmark)
        bar.pack_start(self.star_button, False, False, 0)

        self.bookmarks_button = Gtk.Button.new_from_icon_name("user-bookmarks-symbolic", Gtk.IconSize.SMALL_TOOLBAR)
        self.bookmarks_button.set_relief(Gtk.ReliefStyle.NONE)
        self.bookmarks_button.set_can_focus(False)
        self.bookmarks_button.set_tooltip_text("Bookmarks (Shift-click a bookmark to delete it)")
        self.bookmarks_button.connect("clicked", self.show_bookmarks_menu)
        bar.pack_start(self.bookmarks_button, False, False, 0)

        self.tabs_button = Gtk.Button(label="1")
        self.tabs_button.set_image(Gtk.Image.new_from_icon_name("view-paged-symbolic", Gtk.IconSize.SMALL_TOOLBAR))
        self.tabs_button.set_always_show_image(True)
        self.tabs_button.set_relief(Gtk.ReliefStyle.NONE)
        self.tabs_button.set_can_focus(False)
        self.tabs_button.set_tooltip_text("Tabs (Ctrl+T new, Ctrl+W close, Shift-click a tab to close it)")
        self.tabs_button.connect("clicked", self.show_tabs_menu)
        bar.pack_start(self.tabs_button, False, False, 0)

        self.opacity_scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0.25, 1.0, 0.05)
        self.opacity_scale.set_draw_value(False)
        self.opacity_scale.set_size_request(70, -1)
        self.opacity_scale.set_can_focus(False)
        self.opacity_scale.set_tooltip_text("Opacity")
        self.opacity_scale.set_value(min(1.0, max(0.25, self.settings["opacity"])))
        self.opacity_scale.connect("value-changed", lambda s: self.set_opacity(s.get_value()))
        bar.pack_start(self.opacity_scale, False, False, 0)

        bar.pack_start(self.icon_button("go-up-symbolic", "Hide toolbar (Ctrl+Shift+T)", self.toggle_toolbar), False, False, 0)
        return bar

    def toggle_toolbar(self, *_):
        self.set_toolbar_hidden(self.toolbar.get_visible())

    def set_toolbar_hidden(self, hidden):
        self.toolbar.set_visible(not hidden)
        self.settings["toolbar_hidden"] = hidden
        self.settings.save()

    def set_opacity(self, value):
        value = min(1.0, max(0.25, value))
        self.window.set_opacity(value)
        self.settings["opacity"] = value
        self.settings.save()
        if abs(self.opacity_scale.get_value() - value) > 0.001:
            self.opacity_scale.set_value(value)

    def focus_url(self):
        if not self.toolbar.get_visible():
            self.set_toolbar_hidden(False)
        self.show_window()
        self.url_entry.grab_focus()

    def on_url_entered(self, entry):
        self.load(entry.get_text())
        if self.view:
            self.view.grab_focus()

    # ---------- Tabs ----------

    @property
    def view(self):
        return self.tabs[self.current] if self.tabs else None

    def add_tab(self, url=None, select=True):
        wv = WebKit2.WebView.new_with_context(self.context)
        s = wv.get_settings()
        s.set_enable_developer_extras(False)
        s.set_media_playback_requires_user_gesture(False)
        s.set_enable_smooth_scrolling(True)
        wv.connect("notify::title", self.on_view_changed)
        wv.connect("notify::uri", self.on_view_changed)
        wv.connect("load-changed", self.on_view_changed)
        wv.connect("decide-policy", self.on_decide_policy)
        wv.connect("create", self.on_create)
        # Full-screen videos fill the small window instead of the whole screen.
        wv.connect("enter-fullscreen", lambda *_: True)
        wv.show()
        self.stack.add(wv)
        self.tabs.append(wv)
        if url:
            target = make_url(url)
            if target:
                wv.load_uri(target)
        if select:
            self.select_tab(len(self.tabs) - 1)
        else:
            self.update_chrome()
        self.save_tabs()
        return wv

    def select_tab(self, i):
        if not 0 <= i < len(self.tabs):
            return
        self.current = i
        self.stack.set_visible_child(self.tabs[i])
        self.update_chrome(force=True)
        self.save_tabs()

    def close_tab(self, i):
        if not 0 <= i < len(self.tabs):
            return
        if len(self.tabs) == 1:  # last tab: just hide the window
            self.window.hide()
            return
        wv = self.tabs.pop(i)
        self.stack.remove(wv)
        wv.destroy()  # also stops any playing media
        if self.current >= len(self.tabs) or self.current > i:
            self.current = max(0, self.current - 1)
        self.select_tab(self.current)

    def new_tab(self, *_):
        self.add_tab(None)
        self.focus_url()

    def next_tab(self):
        if self.tabs:
            self.select_tab((self.current + 1) % len(self.tabs))

    def previous_tab(self):
        if self.tabs:
            self.select_tab((self.current - 1) % len(self.tabs))

    def tab_title(self, wv):
        t = wv.get_title()
        if t:
            return t
        host = urlparse(wv.get_uri() or "").hostname
        return host or "New Tab"

    def save_tabs(self):
        if self.restoring:
            return
        self.settings["tabs"] = [wv.get_uri() for wv in self.tabs if wv.get_uri() and wv.get_uri() != "about:blank"]
        self.settings["current_tab"] = self.current
        self.settings.save()

    def on_view_changed(self, wv, *_):
        if wv is self.view:
            self.update_chrome()
        self.save_tabs()

    def update_chrome(self, force=False):
        self.tabs_button.set_label(str(len(self.tabs)))
        wv = self.view
        if not wv:
            return
        uri = wv.get_uri() or ""
        if force or not self.url_entry.has_focus():
            self.url_entry.set_text(uri)
        self.window.set_title(wv.get_title() or "FloatBrowser")
        saved = any(b["url"] == uri for b in self.settings["bookmarks"])
        self.star_button.set_image(Gtk.Image.new_from_icon_name(
            "starred-symbolic" if saved else "non-starred-symbolic", Gtk.IconSize.SMALL_TOOLBAR))

    def show_tabs_menu(self, button):
        m = Gtk.Menu()
        self.menu_item(m, "New Tab\tCtrl+T", lambda *_: self.new_tab())
        m.append(Gtk.SeparatorMenuItem())
        for i, wv in enumerate(self.tabs):
            item = Gtk.CheckMenuItem(label=shorten(self.tab_title(wv), 50))
            item.set_active(i == self.current)
            item.set_draw_as_radio(True)
            item.set_tooltip_text(wv.get_uri() or "")
            item.connect("activate", lambda _it, idx=i: self.close_tab(idx) if self.shift_held() else self.select_tab(idx))
            m.append(item)
        m.append(Gtk.SeparatorMenuItem())
        self.menu_item(m, "Close Tab\tCtrl+W", lambda *_: self.close_tab(self.current))
        self.popup_under(m, button)

    # ---------- Bookmarks ----------

    def toggle_bookmark(self, *_):
        wv = self.view
        uri = wv.get_uri() if wv else None
        if not uri:
            return
        marks = self.settings["bookmarks"]
        if any(b["url"] == uri for b in marks):
            self.settings["bookmarks"] = [b for b in marks if b["url"] != uri]
        else:
            marks.append({"title": self.tab_title(wv), "url": uri})
        self.bookmarks_changed()

    def bookmarks_changed(self):
        self.settings.save()
        self.update_chrome()
        self.rebuild_tray_menu()

    def open_bookmark(self, url):
        if self.shift_held():
            self.settings["bookmarks"] = [b for b in self.settings["bookmarks"] if b["url"] != url]
            self.bookmarks_changed()
            return
        if self.ctrl_held():
            self.add_tab(url, select=False)
        else:
            self.load(url)
        self.show_window()

    def fill_bookmarks(self, menu):
        marks = self.settings["bookmarks"]
        if not marks:
            item = Gtk.MenuItem(label="No bookmarks yet")
            item.set_sensitive(False)
            menu.append(item)
            return
        for b in marks:
            item = self.menu_item(menu, shorten(b["title"], 50), lambda *_, u=b["url"]: self.open_bookmark(u))
            item.set_tooltip_text(b["url"])

    def show_bookmarks_menu(self, button):
        m = Gtk.Menu()
        uri = self.view.get_uri() if self.view else ""
        saved = any(b["url"] == uri for b in self.settings["bookmarks"])
        self.menu_item(m, ("Remove This Page" if saved else "Bookmark This Page") + "\tCtrl+D", self.toggle_bookmark)
        m.append(Gtk.SeparatorMenuItem())
        self.fill_bookmarks(m)
        self.popup_under(m, button)

    # ---------- Menus ----------

    def menu_item(self, menu, label, callback):
        """Adds a menu item. "Title\tShortcut" shows the shortcut dimmed on the right."""
        title, _, shortcut = label.partition("\t")
        if shortcut:
            item = Gtk.MenuItem()
            box = Gtk.Box(spacing=24)
            box.pack_start(Gtk.Label(label=title, xalign=0), True, True, 0)
            hint = Gtk.Label(label=shortcut)
            hint.get_style_context().add_class("dim-label")
            box.pack_end(hint, False, False, 0)
            item.add(box)
        else:
            item = Gtk.MenuItem(label=title)
        item.connect("activate", callback)
        menu.append(item)
        return item

    def popup_under(self, menu, widget):
        menu.show_all()
        menu.attach_to_widget(widget, None)
        menu.popup_at_widget(widget, Gdk.Gravity.SOUTH_WEST, Gdk.Gravity.NORTH_WEST, None)

    @staticmethod
    def modifiers():
        ok, state = Gtk.get_current_event_state()
        return state if ok else Gdk.ModifierType(0)

    def shift_held(self):
        return bool(self.modifiers() & Gdk.ModifierType.SHIFT_MASK)

    def ctrl_held(self):
        return bool(self.modifiers() & Gdk.ModifierType.CONTROL_MASK)

    # ---------- Tray icon ----------

    def build_tray(self):
        if AppIndicator is None:
            return  # no tray support: the window stays in the taskbar instead
        icon = str(ICON_FILE) if ICON_FILE.exists() else "web-browser"
        self.indicator = AppIndicator.Indicator.new(
            "floatbrowser", icon, AppIndicator.IndicatorCategory.APPLICATION_STATUS)
        self.indicator.set_status(AppIndicator.IndicatorStatus.ACTIVE)
        self.indicator.set_title("FloatBrowser")
        self.rebuild_tray_menu()

    def rebuild_tray_menu(self):
        if not self.indicator:
            return
        m = Gtk.Menu()
        self.menu_item(m, "Show / Hide Window", self.toggle_window)
        self.menu_item(m, "Show / Hide Toolbar", self.toggle_toolbar)
        self.menu_item(m, "New Tab", self.new_tab)
        m.append(Gtk.SeparatorMenuItem())
        for pct in (100, 80, 60, 40):
            self.menu_item(m, f"Opacity {pct}%", lambda *_, p=pct: self.set_opacity(p / 100))
        m.append(Gtk.SeparatorMenuItem())
        sub = Gtk.Menu()
        self.fill_bookmarks(sub)
        bm = Gtk.MenuItem(label="Bookmarks")
        bm.set_submenu(sub)
        m.append(bm)
        self.menu_item(m, "Go to YouTube", lambda *_: (self.load(HOME_URL), self.show_window()))
        m.append(Gtk.SeparatorMenuItem())
        self.menu_item(m, "Quit FloatBrowser", self.quit_app)
        m.show_all()
        self.indicator.set_menu(m)

    # ---------- Navigation ----------

    def load(self, text):
        url = make_url(text)
        if url and self.view:
            self.url_entry.set_text(url)
            self.view.load_uri(url)

    def on_decide_policy(self, wv, decision, kind):
        # Ctrl-click (or middle-click) a link to open it in a new background tab.
        if kind == WebKit2.PolicyDecisionType.NAVIGATION_ACTION:
            action = decision.get_navigation_action()
            if action.get_navigation_type() == WebKit2.NavigationType.LINK_CLICKED:
                ctrl = action.get_modifiers() & Gdk.ModifierType.CONTROL_MASK
                if ctrl or action.get_mouse_button() == 2:
                    self.add_tab(action.get_request().get_uri(), select=False)
                    decision.ignore()
                    return True
        return False

    def on_create(self, wv, action):
        # Links that try to open a new window or tab open in this tab instead.
        uri = action.get_request().get_uri()
        if uri and uri != "about:blank":
            if action.get_modifiers() & Gdk.ModifierType.CONTROL_MASK:
                self.add_tab(uri, select=False)
            else:
                wv.load_uri(uri)
        return None

    # ---------- Keyboard shortcuts ----------

    def on_key(self, _win, event):
        state = event.state & Gtk.accelerator_get_default_mod_mask()
        ctrl = Gdk.ModifierType.CONTROL_MASK
        shift = Gdk.ModifierType.SHIFT_MASK
        alt = Gdk.ModifierType.MOD1_MASK
        key = Gdk.keyval_to_lower(event.keyval)
        name = Gdk.keyval_name(key) or ""
        wv = self.view

        def do(fn):
            fn()
            return True

        if state == ctrl:
            actions = {
                "l": self.focus_url,
                "r": lambda: wv and wv.reload(),
                "bracketleft": lambda: wv and wv.go_back(),
                "bracketright": lambda: wv and wv.go_forward(),
                "t": self.new_tab,
                "w": lambda: self.close_tab(self.current),
                "Tab": self.next_tab,
                "Page_Down": self.next_tab,
                "Page_Up": self.previous_tab,
                "d": self.toggle_bookmark,
                "minus": lambda: self.set_opacity(self.window.get_opacity() - 0.1),
                "equal": lambda: self.set_opacity(self.window.get_opacity() + 0.1),
                "plus": lambda: self.set_opacity(self.window.get_opacity() + 0.1),
                "h": self.window.hide,
                "q": self.quit_app,
            }
            if name in actions:
                return do(actions[name])
        elif state == ctrl | shift:
            if name == "t":
                return do(self.toggle_toolbar)
            if name in ("ISO_Left_Tab", "Tab"):
                return do(self.previous_tab)
        elif state == alt:
            if name == "Left":
                return do(lambda: wv and wv.go_back())
            if name == "Right":
                return do(lambda: wv and wv.go_forward())
        elif state == 0 and name == "F5":
            return do(lambda: wv and wv.reload())
        elif state == 0 and name == "Escape" and self.url_entry.has_focus():
            self.update_chrome(force=True)
            return do(lambda: wv and wv.grab_focus())
        return False


def main():
    GLib.set_prgname("floatbrowser")  # matches StartupWMClass in floatbrowser.desktop
    GLib.set_application_name("FloatBrowser")
    app = FloatBrowser()
    return app.run(sys.argv)


if __name__ == "__main__":
    sys.exit(main())
