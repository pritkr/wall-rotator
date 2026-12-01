#!/bin/bash

# Configuration
INTERVAL=900 # 15 minutes in seconds
KEYWORDS=("spiderman" "cyberpunk" "nature" "landscape" "cars" "abstract")
WALL_FILE="$HOME/.config/hypr/wallpaper.jpg"

while true; do
    # Pick a random keyword from the array
    RANDOM_KEYWORD="${KEYWORDS[$RANDOM % ${#KEYWORDS[@]}]}"
    
    # Ask Wallhaven for a random image matching the keyword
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

    # If we found an image, download and apply it
    if [ -n "$URL" ]; then
        wget -q -U "Mozilla/5.0" "$URL" -O "$WALL_FILE"
        
        # Update hyprpaper config
        cat << CONFFILE > ~/.config/hypr/hyprpaper.conf
preload = $WALL_FILE
wallpaper = ,$WALL_FILE
ipc = off
CONFFILE
        
        # Restart hyprpaper gracefully
        killall hyprpaper 2>/dev/null
        hyprpaper >/dev/null 2>&1 &
        
        notify-send "Wallpaper" "Switched to: $RANDOM_KEYWORD"
    fi
    
    # Wait for the next cycle
    sleep $INTERVAL
done
