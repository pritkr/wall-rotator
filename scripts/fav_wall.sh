#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=wall_fav_lib.sh
source "$SCRIPT_DIR/wall_fav_lib.sh"

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
CACHE_DIR="${WALL_ROTATOR_CACHE_DIR:-$CONFIG_DIR/wall_cache}"
mkdir -p -- "$CACHE_DIR"

notify() {
    local urgency="$1" title="$2" body="$3"
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -u "$urgency" -t 2500 "$title" "$body"
    fi
}

# Serialize toggles so rapid key presses cannot race each other.
LOCK_FILE="$CONFIG_DIR/.fav_wall.lock"
exec 9>"$LOCK_FILE" || exit 1
if ! flock -w 5 9; then
    notify low "Wallpaper Rotator" "Favorite toggle is still busy, try again."
    echo "Another favorite toggle is already running."
    exit 1
fi

FAV_DIR=$(wall_fav_dir) || {
    notify critical "Wallpaper Rotator" "Error: no writable favorites directory!"
    echo "Error: no writable favorites directory."
    exit 1
}

# Find the newest swaybg process, which is the one currently displaying.
PID=$(pgrep -xn swaybg)
WALL=""

if [ -n "$PID" ]; then
    # Read cmdline arguments separated by null byte, and find the argument after -i
    WALL=$(tr '\0' '\n' < "/proc/$PID/cmdline" 2>/dev/null | grep -A 1 '^-i$' | tail -n 1)
fi

if [ -z "$WALL" ]; then
    notify critical "Wallpaper Rotator" "Error: No active wallpaper detected!"
    echo "No active wallpaper found."
    exit 1
fi

FILENAME=$(basename -- "$WALL")
DEST="$FAV_DIR/$FILENAME"
CACHE_PATH="$CACHE_DIR/$FILENAME"

# If the displayed file vanished (for example the offload drive was unmounted),
# fall back to the cached copy so the toggle keeps working.
if [ ! -f "$WALL" ] && [ -f "$CACHE_PATH" ]; then
    WALL="$CACHE_PATH"
fi

if [ -f "$DEST" ]; then
    # Already favorited. Toggle it off (unfavorite).
    if [ -f "$WALL" ] && { [ "$WALL" = "$DEST" ] || [[ "$WALL" == "$WALL_FAV_PRIMARY/"* ]] || [[ "$WALL" == "$WALL_FAV_FALLBACK/"* ]]; }; then
        # swaybg is displaying a favorites copy. Keep a cache copy and point
        # swaybg at it so the display doesn't break when the favorite is removed.
        if [ ! -f "$CACHE_PATH" ] && ! cp -- "$WALL" "$CACHE_PATH"; then
            notify critical "Wallpaper Rotator" "Could not remove from favorites: ❌\n$FILENAME"
            echo "Error: could not copy $FILENAME to cache."
            exit 1
        fi
        if ! rm -f -- "$WALL"; then
            notify critical "Wallpaper Rotator" "Could not remove from favorites: ❌\n$FILENAME"
            echo "Error: could not remove $WALL."
            exit 1
        fi
        # The displayed copy can live in the other favorites directory (for
        # example after the offload drive was mounted). Make sure the actual
        # favorite entry is gone too, otherwise the next press would see it
        # again and try to remove instead of re-adding.
        if [ "$WALL" != "$DEST" ] && [ -f "$DEST" ]; then
            if ! rm -f -- "$DEST"; then
                notify critical "Wallpaper Rotator" "Could not remove from favorites: ❌\n$FILENAME"
                echo "Error: could not remove $DEST."
                exit 1
            fi
        fi
        # Also drop the local fallback copy, otherwise an unfavorited image
        # would come back when the offload drive is unmounted.
        FALLBACK_COPY="$WALL_FAV_FALLBACK/$FILENAME"
        if [ "$FALLBACK_COPY" != "$WALL" ] && [ "$FALLBACK_COPY" != "$DEST" ] && [ -f "$FALLBACK_COPY" ]; then
            rm -f -- "$FALLBACK_COPY" || true
        fi
        pkill swaybg
        sleep 0.2
        swaybg -o "*" -i "$CACHE_PATH" -m fill &
    else
        # The displayed wallpaper is not the favorite copy (or it is already
        # gone); just delete the favorite.
        if ! rm -f -- "$DEST"; then
            notify critical "Wallpaper Rotator" "Could not remove from favorites: ❌\n$FILENAME"
            echo "Error: could not remove $DEST."
            exit 1
        fi
    fi

    notify low "Wallpaper Rotator" "Removed from favorites: ❌\n$FILENAME"
    echo "Removed from favorites: $FILENAME"
else
    # Not favorited yet. Toggle it on (favorite).
    if [ ! -f "$WALL" ]; then
        notify critical "Wallpaper Rotator" "Error: active wallpaper file is missing!"
        echo "Error: active wallpaper file is missing: $WALL"
        exit 1
    fi

    if ! cp -- "$WALL" "$DEST"; then
        notify critical "Wallpaper Rotator" "Could not add to favorites: ❌\n$FILENAME"
        echo "Error: could not copy $WALL to $DEST."
        exit 1
    fi

    if wall_fav_using_fallback; then
        notify normal "Wallpaper Rotator" "Added to favorites: ❤️\n$FILENAME\n(saved locally; offload drive not mounted)"
    else
        notify normal "Wallpaper Rotator" "Added to favorites: ❤️\n$FILENAME"
    fi
    echo "Added to favorites: $FILENAME"
fi
