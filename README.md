# FloatBrowser

A small macOS browser window that stays on top of everything, even over apps in full-screen mode.
Use it to keep a video, docs page, or chat visible while you work in another app.

- Floats above all windows and on every desktop (Space), including full-screen apps
- Adjustable transparency (25%–100%)
- Collapsible toolbar for a clean, video-only look
- No Dock icon; controlled from a menu-bar icon
- Remembers its size, position, last page, opacity, and your website logins between launches
- Links that try to open a new tab open in the same window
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
cd Floating-Browser
./build.sh
```

This builds `FloatBrowser.app` into `~/Applications`. Open it from there, from Spotlight (⌘ Space → "FloatBrowser"), or with:

```sh
open ~/Applications/FloatBrowser.app
```

To start it automatically when you log in: **System Settings → General → Login Items → +** and pick `FloatBrowser.app`.

To update after pulling new code, just run `./build.sh` again (quit the app first).

## Usage

The window opens in the bottom-right corner of your screen. Drag its title bar to move it, and drag an edge to resize it.

**Toolbar:** back, forward, reload, address bar, opacity slider, and a button to hide the toolbar.
In the address bar, type a web address (`youtube.com`) or any words to search Google.

**Menu-bar icon** (the picture-in-picture symbol at the top right of your screen):

- Show / Hide Window
- Show / Hide Toolbar
- Opacity 100% / 80% / 60% / 40%
- Go to YouTube
- Quit FloatBrowser

Closing the window with the red button only hides it. Use the menu-bar icon to bring it back or to quit.

### Keyboard shortcuts

Click inside the window first so it receives the keys.

| Shortcut | Action |
| --- | --- |
| ⌘ L | Jump to the address bar |
| ⌘ R | Reload |
| ⌘ [ / ⌘ ] | Back / Forward |
| ⌘ ⇧ T | Show / hide the toolbar |
| ⌘ − / ⌘ = | More / less transparent |
| ⌘ W | Hide the window |
| ⌘ Q | Quit |
| ⌘ C / V / X / A / Z | Copy, paste, cut, select all, undo |

You can also pinch to zoom and swipe with two fingers to go back and forward.

## Uninstall

Quit the app from the menu-bar icon, then:

```sh
rm -rf ~/Applications/FloatBrowser.app
defaults delete local.floatbrowser
```
