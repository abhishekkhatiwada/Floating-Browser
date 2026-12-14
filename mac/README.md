# FloatBrowser for macOS

A small macOS browser window that stays on top of everything, even over apps in full-screen mode.
Use it to keep a video, docs page, or chat visible while you work in another app.

- Floats above all windows and on every desktop (Space), including full-screen apps
- Adjustable transparency (25%–100%)
- Collapsible toolbar for a clean, video-only look
- No Dock icon; controlled from a menu-bar icon
- Tabs, with a compact tab menu that takes no extra space
- Bookmarks, from the toolbar or the menu-bar icon
- Remembers its size, position, open tabs, bookmarks, opacity, and your website logins between launches
- Links that try to open a new tab open in the same tab (⌘-click to open in a new tab)
- Videos stay inside the small window instead of going full-screen

## Requirements

- macOS 13 (Ventura) or later
- Xcode Command Line Tools (for the Swift compiler). Install with:

  ```sh
  xcode-select --install
  ```

## Install

```sh
git clone https://github.com/abhishekkhatiwada/Floating-Browser.git
cd Floating-Browser/mac
./build.sh
```

This builds `FloatBrowser.app` into `~/Applications`. Open it from there, from Spotlight (⌘ Space → "FloatBrowser"), or with:

```sh
open ~/Applications/FloatBrowser.app
```

To start it automatically when you log in: **System Settings → General → Login Items → +** and pick `FloatBrowser.app`.

To update after pulling new code, run `./build.sh` again from the `mac` folder (quit the app first).

If the app is already running with its window hidden, opening it again (Spotlight, Finder or `open`) brings the window back.

## Usage

The window opens in the bottom-right corner of your screen. Drag its title bar to move it, and drag an edge to resize it.

**Toolbar:** back, forward, reload, address bar, bookmark star, bookmarks list, tabs button, opacity slider, and a button to hide the toolbar.
In the address bar, type a web address (`youtube.com`) or any words to search Google.

**Menu-bar icon** (the picture-in-picture symbol at the top right of your screen):

- Show / Hide Window
- Show / Hide Toolbar
- New Tab
- Opacity 100% / 80% / 60% / 40%
- Bookmarks (open any saved page)
- Go to YouTube
- Quit FloatBrowser

Closing the window with the red button only hides it. Use the menu-bar icon to bring it back or to quit.

### Tabs

The tabs button in the toolbar (two overlapping squares) shows how many tabs are open. Click it to see the list.

- **Open a new tab:** press ⌘ T, or click the tabs button → **New Tab**. The cursor goes to the address bar so you can type right away.
- **Switch tabs:** click the tabs button and pick a tab (the current one has a checkmark), or press ⌃ Tab / ⌘ ⇧ ] for the next tab and ⌘ ⇧ [ for the previous one.
- **Close a tab:** press ⌘ W, or click the tabs button → **Close Tab**. To close a different tab, open the list and hold ⌥ (Option): each tab turns into **Close “…”**. Closing the last tab hides the window instead.
- **Open a link in a new tab:** ⌘-click it. The tab opens in the background.

Each tab keeps its own back/forward history. Open tabs come back the next time you launch the app.

### Bookmarks

- **Bookmark a page:** click the star in the toolbar or press ⌘ D. The star turns yellow when the page is saved. Click it again (or press ⌘ D) to remove the bookmark.
- **Open a bookmark:** click the book button in the toolbar and pick a page, or use **Bookmarks** in the menu-bar icon (works even when the toolbar is hidden). ⌘-click a bookmark to open it in a new tab.
- **Delete a bookmark:** open the bookmarks list and hold ⌥ (Option): each bookmark turns into **Delete “…”**.

### Keyboard shortcuts

Click inside the window first so it receives the keys.

| Shortcut | Action |
| --- | --- |
| ⌘ L | Jump to the address bar |
| ⌘ R | Reload |
| ⌘ [ / ⌘ ] | Back / Forward |
| ⌘ T | New tab |
| ⌘ W | Close tab (hides the window on the last tab) |
| ⌃ Tab or ⌘ ⇧ ] | Next tab |
| ⌘ ⇧ [ | Previous tab |
| ⌘ D | Bookmark / un-bookmark this page |
| ⌘ ⇧ T | Show / hide the toolbar |
| ⌘ − / ⌘ = | More / less transparent |
| ⌘ H | Hide the window |
| ⌘ Q | Quit |
| ⌘ C / V / X / A / Z | Copy, paste, cut, select all, undo |

You can also pinch to zoom and swipe with two fingers to go back and forward.

## Uninstall

Quit the app from the menu-bar icon, then:

```sh
rm -rf ~/Applications/FloatBrowser.app
defaults delete local.floatbrowser
```
