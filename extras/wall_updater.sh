#!/bin/bash

KEYWORDS=("spiderman" "cyberpunk" "nature" "landscape" "cars" "abstract" "space" "neon")

while true; do
    notify-send "Wallpapers" "Updating backgrounds for workspaces 1-6..."
    
    for i in {1..6}; do
        RANDOM_KEYWORD="${KEYWORDS[$RANDOM % ${#KEYWORDS[@]}]}"
        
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
' "$RANDOM_KEYWORD")

        if [ -n "$URL" ]; then
            wget -q -U "Mozilla/5.0" "$URL" -O "$HOME/.config/hypr/wall${i}.jpg"
        fi
    done
    
    notify-send "Wallpapers" "Workspaces 1-6 updated successfully!"
    
    # Reload the current active workspace wallpaper immediately
    WS=$(hyprctl activeworkspace -j 2>/dev/null | grep '"id":' | head -n 1 | awk -F': ' '{print $2}' | sed 's/,//')
    if [ -n "$WS" ]; then
        WALL="$HOME/.config/hypr/wall${WS}.jpg"
        if [ -f "$WALL" ]; then
            echo "preload = $WALL" > /tmp/hyprpaper-ws.conf
            echo "wallpaper = ,$WALL" >> /tmp/hyprpaper-ws.conf
            echo "ipc = off" >> /tmp/hyprpaper-ws.conf
            killall hyprpaper 2>/dev/null
            hyprpaper -c /tmp/hyprpaper-ws.conf >/dev/null 2>&1 &
        fi
    fi
    
    # Wait 15 minutes
    sleep 900
done
