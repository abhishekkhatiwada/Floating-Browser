# FloatBrowser for Windows

A small browser window that stays on top of your other windows.
Use it to keep a video, docs page, or chat visible while you work in another app.

- Stays above other windows, including full-screen videos and browsers
- Adjustable transparency (25%–100%)
- Collapsible toolbar for a clean, video-only look
- No taskbar button; controlled from a tray icon (next to the clock)
- Tabs, with a compact tab menu that takes no extra space
- Bookmarks, from the toolbar or the tray icon
- Remembers its size, position, open tabs, bookmarks, opacity, and your website logins between launches
- Links that try to open a new tab open in the same tab (Ctrl-click to open in a new tab)
- Videos stay inside the small window instead of going full-screen
- Opening it again while it's running brings back its window

**Limitation:** Windows doesn't let any window float over games running in *exclusive* full-screen mode. Switch the game to *borderless* or *windowed* full screen to see FloatBrowser over it.

## Requirements

- Windows 10 or 11 (64-bit, x64 or ARM)
- Microsoft Edge WebView2 Runtime. It comes with Windows 10 and 11; if FloatBrowser says it is missing, install it from <https://developer.microsoft.com/microsoft-edge/webview2/>.
- To build it: the .NET 8 SDK. Install it in PowerShell with:

  ```powershell
  winget install Microsoft.DotNet.SDK.8
  ```

  Or download it from <https://dotnet.microsoft.com/download/dotnet/8.0>. Open a new terminal afterwards.

The installed app includes everything it needs, so .NET is only needed for building. You can copy the installed `FloatBrowser.exe` to another PC that doesn't have .NET.

## Install

In PowerShell:

```powershell
git clone https://github.com/abhishekkhatiwada/Floating-Browser.git
cd Floating-Browser\windows
powershell -ExecutionPolicy Bypass -File install.ps1
```

This builds FloatBrowser into `%LOCALAPPDATA%\Programs\FloatBrowser`, adds it to the Start menu, and opens it.

To start it automatically when you sign in, run the installer with `-Startup`:

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1 -Startup
```

To update after pulling new code, run `install.ps1` again. It quits the running copy first.

## Usage

The window opens in the bottom-right corner of your screen. Drag its title bar to move it, and drag an edge to resize it.

**Toolbar:** back, forward, reload, address bar, bookmark star, bookmarks list, tabs button, opacity slider, and a button to hide the toolbar.
In the address bar, type a web address (`youtube.com`) or any words to search Google.

**Tray icon** (next to the clock; if you don't see it, click the **^** arrow to show hidden icons, and drag it out to keep it visible). Left-click it to show or hide the window. Right-click it for:

- Show / Hide Window
- Show / Hide Toolbar
- New Tab
- Opacity 100% / 80% / 60% / 40%
- Bookmarks (open any saved page)
- Go to YouTube
- Quit FloatBrowser

Closing the window with the X button only hides it. Use the tray icon to bring it back or to quit. Opening FloatBrowser again from the Start menu also brings the window back.

### Tabs

The tabs button in the toolbar (two overlapping squares) shows how many tabs are open. Click it to see the list.

- **Open a new tab:** press Ctrl+T, or click the tabs button → **New Tab**. The cursor goes to the address bar so you can type right away.
- **Switch tabs:** click the tabs button and pick a tab (the current one has a checkmark), or press Ctrl+Tab / Ctrl+Page Down for the next tab and Ctrl+Shift+Tab / Ctrl+Page Up for the previous one.
- **Close a tab:** press Ctrl+W, or click the tabs button → **Close Tab**. To close a different tab, hold Shift and click it in the list. Closing the last tab hides the window instead.
- **Open a link in a new tab:** Ctrl-click it. The tab opens in the background.

Each tab keeps its own back/forward history. Open tabs come back the next time you launch the app.

### Bookmarks

- **Bookmark a page:** click the star in the toolbar or press Ctrl+D. The star turns yellow when the page is saved. Click it again (or press Ctrl+D) to remove the bookmark.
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

Ctrl+scroll zooms the page.

## Where your data is kept

- Settings, tabs and bookmarks: `%APPDATA%\FloatBrowser\settings.json`
- Website data and logins: `%LOCALAPPDATA%\FloatBrowser\WebView2`

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

This quits FloatBrowser and removes the app, its shortcuts, and its data. Add `-KeepData` to keep your tabs, bookmarks, settings and logins.

## Build without installing

```powershell
dotnet run
```
