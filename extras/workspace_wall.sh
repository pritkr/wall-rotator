#!/bin/bash
# Minimal script to switch wallpaper based on active workspace

update_wall() {
    local ws=$1
    WALL="$HOME/.config/hypr/wall${ws}.jpg"
    if [ ! -f "$WALL" ]; then
        WALL="$HOME/.config/hypr/wallpaper.jpg"
    fi
    # Use swaybg which is much more reliable than hyprpaper for this
    killall swaybg 2>/dev/null
    swaybg -i "$WALL" -m fill >/dev/null 2>&1 &
}

# Initial wallpaper
update_wall 1

# Socket listener for workspace changes
socat -U - UNIX-CONNECT:/tmp/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock | while read -r line; do
    if [[ "$line" == "workspace>>"* ]]; then
        WS="${line#*>>}"
        update_wall "$WS"
    fi
done
