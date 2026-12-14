# FloatBrowser for Linux

A small browser window that stays on top of your other windows and shows on every workspace.
Use it to keep a video, docs page, or chat visible while you work in another app.

- Stays above other windows, on every workspace
- Adjustable transparency (25%–100%)
- Collapsible toolbar for a clean, video-only look
- Tray icon (where your desktop supports one) for showing, hiding and quitting
- Tabs, with a compact tab menu that takes no extra space
- Bookmarks, from the toolbar or the tray icon
- Remembers its size, position, open tabs, bookmarks, opacity, and your website logins between launches
- Links that try to open a new tab open in the same tab (Ctrl-click to open in a new tab)
- Videos stay inside the small window instead of going full-screen
- Opening it again while it's running brings back its window

It is a single Python file using GTK 3 and WebKitGTK, so there is nothing to compile.

## Requirements

- A Linux desktop: GNOME, KDE Plasma, Xfce, Cinnamon, MATE and others
- Python 3, PyGObject, GTK 3 and WebKit2GTK (4.1 or 4.0). `install.sh` installs these for you on Debian/Ubuntu/Mint, Fedora, Arch/Manjaro and openSUSE.
- Optional, for the tray icon: libayatana-appindicator. On GNOME you also need the **AppIndicator and KStatusNotifierItem Support** extension (Ubuntu has it on by default).

### Wayland

On GNOME with Wayland (the default on Ubuntu and Fedora), apps aren't allowed to keep their own window on top. FloatBrowser works around this by running through XWayland, which comes with these systems, so it stays on top without you doing anything.

To run it as a native Wayland app instead (it then won't stay on top on GNOME), start it with `FLOATBROWSER_WAYLAND=1 floatbrowser`. On GNOME you can still pin it manually by right-clicking its title bar → **Always on Top**.

## Install

```sh
git clone https://github.com/abhishekkhatiwada/Floating-Browser.git
cd Floating-Browser/linux
./install.sh
```

The script asks for your password to install the system packages. It then:
- copies FloatBrowser to `~/.local/share/floatbrowser/app`
- adds it to your applications menu
- adds a `floatbrowser` command in `~/.local/bin`
- opens it

Options:

- `./install.sh --autostart` also starts FloatBrowser when you log in.
- `./install.sh --no-deps` skips installing system packages, if you'd rather install them yourself:

  | Distribution | Packages |
  | --- | --- |
  | Debian / Ubuntu / Mint | `python3-gi gir1.2-gtk-3.0 gir1.2-webkit2-4.1` (or `gir1.2-webkit2-4.0`), optional `gir1.2-ayatanaappindicator3-0.1` |
  | Fedora | `python3-gobject gtk3 webkit2gtk4.1`, optional `libayatana-appindicator-gtk3` |
  | Arch / Manjaro | `python-gobject gtk3 webkit2gtk-4.1`, optional `libayatana-appindicator` |
  | openSUSE | `python3-gobject python3-gobject-Gdk typelib-1_0-Gtk-3_0 typelib-1_0-WebKit2-4_1`, optional `typelib-1_0-AyatanaAppIndicator3-0_1` |

To try it without installing, run `python3 floatbrowser.py` from this folder.

To update after pulling new code, run `./install.sh` again. It quits the running copy first.

## Usage

The window opens in the bottom-right corner of your screen. Drag its title bar to move it, and drag an edge to resize it.

**Toolbar:** back, forward, reload, address bar, bookmark star, bookmarks list, tabs button, opacity slider, and a button to hide the toolbar.
In the address bar, type a web address (`youtube.com`) or any words to search Google.

**Tray icon** (in the top bar or panel, if your desktop shows tray icons):

- Show / Hide Window
- Show / Hide Toolbar
- New Tab
- Opacity 100% / 80% / 60% / 40%
- Bookmarks (open any saved page)
- Go to YouTube
- Quit FloatBrowser

With a tray icon, closing the window only hides it: use the tray icon or open FloatBrowser again to bring it back. Without a tray icon, the window stays in your taskbar and closing it quits FloatBrowser.

### Tabs

The tabs button in the toolbar shows how many tabs are open. Click it to see the list.

- **Open a new tab:** press Ctrl+T, or click the tabs button → **New Tab**. The cursor goes to the address bar so you can type right away.
- **Switch tabs:** click the tabs button and pick a tab (the current one is marked), or press Ctrl+Tab / Ctrl+Page Down for the next tab and Ctrl+Shift+Tab / Ctrl+Page Up for the previous one.
- **Close a tab:** press Ctrl+W, or click the tabs button → **Close Tab**. To close a different tab, hold Shift and click it in the list. Closing the last tab hides the window instead.
- **Open a link in a new tab:** Ctrl-click or middle-click it. The tab opens in the background.

Each tab keeps its own back/forward history. Open tabs come back the next time you launch the app.

### Bookmarks

- **Bookmark a page:** click the star in the toolbar or press Ctrl+D. The star fills in when the page is saved. Click it again (or press Ctrl+D) to remove the bookmark.
- **Open a bookmark:** click the bookmarks button in the toolbar and pick a page, or use **Bookmarks** in the tray icon menu (works even when the toolbar is hidden). Ctrl-click a bookmark to open it in a new tab.
- **Delete a bookmark:** hold Shift and click it in the bookmarks list.

### Keyboard shortcuts

Click inside the window first so it receives the keys.

| Shortcut | Action |
| --- | --- |
| Ctrl+L | Jump to the address bar |
| Ctrl+R or F5 | Reload |
| Alt+← / Alt+→ (or Ctrl+[ / Ctrl+]) | Back / Forward |
| Ctrl+T | New tab |
| Ctrl+W | Close tab (hides the window on the last tab) |
| Ctrl+Tab or Ctrl+Page Down | Next tab |
| Ctrl+Shift+Tab or Ctrl+Page Up | Previous tab |
| Ctrl+D | Bookmark / un-bookmark this page |
| Ctrl+Shift+T | Show / hide the toolbar |
| Ctrl+− / Ctrl+= | More / less transparent |
| Ctrl+H | Hide the window |
| Ctrl+Q | Quit |

## Where your data is kept

- Settings, tabs and bookmarks: `~/.config/floatbrowser/settings.json`
- Website data and logins: `~/.local/share/floatbrowser` and `~/.cache/floatbrowser`

## Troubleshooting

- **The page is blank or the window flickers** (seen with some NVIDIA drivers): start it with `WEBKIT_DISABLE_DMABUF_RENDERER=1 floatbrowser`. If that fixes it, add `export WEBKIT_DISABLE_DMABUF_RENDERER=1` to the launcher in `~/.local/bin/floatbrowser`.
- **Transparency does nothing:** your desktop needs a compositor. GNOME and KDE always have one; in Xfce turn it on under **Window Manager Tweaks → Compositor**.
- **No tray icon on GNOME:** install and enable the **AppIndicator and KStatusNotifierItem Support** extension, then log out and back in.
- **Videos don't play** (some sites need codecs): install the GStreamer plugins, e.g. `gstreamer1.0-plugins-good gstreamer1.0-plugins-bad gstreamer1.0-libav` on Debian/Ubuntu.

## Uninstall

```sh
./uninstall.sh
```

This quits FloatBrowser and removes the app, its menu entry, and its data. Add `--keep-data` to keep your tabs, bookmarks, settings and logins. System packages such as GTK and WebKitGTK are left installed.
