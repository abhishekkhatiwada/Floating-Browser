# FloatBrowser

A small browser window that stays on top of everything, so you can keep a video, docs page, or chat visible while you work in another app.

- Floats above other windows, on every desktop or workspace
- Adjustable transparency (25%–100%)
- Collapsible toolbar for a clean, video-only look
- Tabs and bookmarks
- Remembers its size, position, open tabs, bookmarks, opacity, and your website logins between launches
- Videos stay inside the small window instead of going full-screen

Each platform has its own native version in its own folder, with its own install guide:

| Platform | Folder | Built with | Install guide |
| --- | --- | --- | --- |
| macOS 13+ | [`mac/`](mac/) | Swift, AppKit, WebKit | [mac/README.md](mac/README.md) |
| Windows 10 / 11 | [`windows/`](windows/) | C# (.NET 8), WinForms, WebView2 | [windows/README.md](windows/README.md) |
| Linux | [`linux/`](linux/) | Python 3, GTK 3, WebKitGTK | [linux/README.md](linux/README.md) |

## Quick install

```sh
git clone https://github.com/abhishekkhatiwada/Floating-Browser.git
cd Floating-Browser
```

- **macOS:** `cd mac && ./build.sh`
- **Windows** (PowerShell, needs the .NET 8 SDK to build): `cd windows; powershell -ExecutionPolicy Bypass -File install.ps1`
- **Linux:** `cd linux && ./install.sh`

The shortcuts are the same on every platform, with ⌘ on macOS and Ctrl on Windows and Linux.
