#!/bin/bash

KEYWORD="${1:-landscape}"
WALL_FILE="$HOME/.config/hypr/wallpaper.jpg"

notify-send "Wallpaper" "Searching Wallhaven for: $KEYWORD"

URL=$(python3 -c '
import urllib.request, urllib.parse, json, sys
query = sys.argv[1]
url = f"https://wallhaven.cc/api/v1/search?q={urllib.parse.quote(query)}&sorting=random"
req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
try:
    with urllib.request.urlopen(req) as res:
        data = json.loads(res.read().decode("utf-8"))
        if data["data"]: print(data["data"][0]["path"])
except: pass
' "$KEYWORD")

if [ -z "$URL" ]; then
    notify-send "Error" "No image found for: $KEYWORD"
    exit 1
fi

wget -q -U "Mozilla/5.0" "$URL" -O "$WALL_FILE"

cat << CONFFILE > ~/.config/hypr/hyprpaper.conf
preload = $WALL_FILE
wallpaper = ,$WALL_FILE
ipc = off
CONFFILE

killall hyprpaper 2>/dev/null
hyprpaper >/dev/null 2>&1 &
notify-send "Wallpaper" "Applied: $KEYWORD"
