#!/bin/sh
# Removes FloatBrowser for the current user.
# Usage:  ./uninstall.sh [--keep-data]
#   --keep-data   keep your tabs, bookmarks, settings and website logins
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}"

pkill -f "floatbrowser/app/floatbrowser.py" 2>/dev/null || true

rm -f "$HOME/.local/bin/floatbrowser" \
      "$DATA/applications/floatbrowser.desktop" \
      "$DATA/icons/hicolor/256x256/apps/floatbrowser.png" \
      "$CONF/autostart/floatbrowser.desktop"
rm -rf "$DATA/floatbrowser/app"

if [ "$1" != "--keep-data" ]; then
  rm -rf "$DATA/floatbrowser" "$CONF/floatbrowser" "$CACHE/floatbrowser"
fi
echo "FloatBrowser has been removed. (System packages such as GTK and WebKitGTK were left installed.)"
