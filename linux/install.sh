#!/bin/sh
# Installs FloatBrowser for the current user.
# Usage (from this folder):  ./install.sh [--autostart] [--no-deps]
#   --autostart   also start FloatBrowser when you log in
#   --no-deps     don't install system packages (install them yourself, see README)
set -e
cd "$(dirname "$0")"

AUTOSTART=0
DEPS=1
for arg in "$@"; do
  case "$arg" in
    --autostart) AUTOSTART=1 ;;
    --no-deps) DEPS=0 ;;
    *) echo "Unknown option: $arg"; exit 1 ;;
  esac
done

SUDO=""
[ "$(id -u)" -ne 0 ] && SUDO="sudo"

install_deps() {
  if command -v apt-get >/dev/null 2>&1; then
    WEBKIT=gir1.2-webkit2-4.1
    apt-cache show "$WEBKIT" >/dev/null 2>&1 || WEBKIT=gir1.2-webkit2-4.0
    $SUDO apt-get install -y python3 python3-gi gir1.2-gtk-3.0 "$WEBKIT"
    $SUDO apt-get install -y gir1.2-ayatanaappindicator3-0.1 || echo "(Tray icon library not available; continuing without it.)"
  elif command -v dnf >/dev/null 2>&1; then
    $SUDO dnf install -y python3 python3-gobject gtk3 webkit2gtk4.1
    $SUDO dnf install -y libayatana-appindicator-gtk3 || echo "(Tray icon library not available; continuing without it.)"
  elif command -v pacman >/dev/null 2>&1; then
    $SUDO pacman -S --needed --noconfirm python python-gobject gtk3 webkit2gtk-4.1
    $SUDO pacman -S --needed --noconfirm libayatana-appindicator || echo "(Tray icon library not available; continuing without it.)"
  elif command -v zypper >/dev/null 2>&1; then
    $SUDO zypper install -y python3-gobject python3-gobject-Gdk typelib-1_0-Gtk-3_0 typelib-1_0-WebKit2-4_1
    $SUDO zypper install -y typelib-1_0-AyatanaAppIndicator3-0_1 || echo "(Tray icon library not available; continuing without it.)"
  else
    echo "Couldn't find apt, dnf, pacman or zypper. Install Python 3 GObject, GTK 3 and WebKit2GTK yourself (see README), then run: ./install.sh --no-deps"
    exit 1
  fi
}

[ "$DEPS" -eq 1 ] && install_deps

# Check that everything FloatBrowser needs can be loaded.
python3 - <<'PY'
import gi
gi.require_version("Gtk", "3.0")
try:
    gi.require_version("WebKit2", "4.1")
except ValueError:
    gi.require_version("WebKit2", "4.0")
from gi.repository import Gtk, WebKit2
PY

DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APPDIR="$DATA/floatbrowser/app"
BIN="$HOME/.local/bin"

pkill -f "floatbrowser/app/floatbrowser.py" 2>/dev/null || true

mkdir -p "$APPDIR" "$BIN" "$DATA/applications" "$DATA/icons/hicolor/256x256/apps"
cp floatbrowser.py floatbrowser.png "$APPDIR/"
cp floatbrowser.png "$DATA/icons/hicolor/256x256/apps/floatbrowser.png"

cat > "$BIN/floatbrowser" <<SH
#!/bin/sh
exec python3 "$APPDIR/floatbrowser.py" "\$@"
SH
chmod +x "$BIN/floatbrowser"

sed "s|^Exec=.*|Exec=$BIN/floatbrowser|" floatbrowser.desktop > "$DATA/applications/floatbrowser.desktop"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DATA/applications" >/dev/null 2>&1 || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q "$DATA/icons/hicolor" >/dev/null 2>&1 || true

if [ "$AUTOSTART" -eq 1 ]; then
  CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
  mkdir -p "$CONF/autostart"
  cp "$DATA/applications/floatbrowser.desktop" "$CONF/autostart/"
  echo "FloatBrowser will start when you log in."
fi

echo "Installed. Open FloatBrowser from your applications menu, or run: floatbrowser"
case ":$PATH:" in *":$BIN:"*) ;; *) echo "Note: $BIN is not on your PATH, so use the applications menu or $BIN/floatbrowser." ;; esac

nohup "$BIN/floatbrowser" >/dev/null 2>&1 &
