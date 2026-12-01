#!/usr/bin/env bash
#
# wall_rotator.sh - Hyprland/Wayland wallpaper rotator.
#
# Rotates the desktop wallpaper every WALL_ROTATOR_INTERVAL seconds. When
# online it pulls a random high-rated image from the Wallhaven API; otherwise
# (or on a 30% roll) it plays through the local favorites folder without
# repeating an image until the playlist is exhausted.
#
# Companion scripts:
#   wall_fav_lib.sh  - shared favorites directory handling (required)
#   fav_wall.sh      - favorite/unfavorite the currently displayed wallpaper
#   download_wall.sh - add specific Wallhaven images to favorites
#
# Usage:
#   ./wall_rotator.sh          # run forever
#   ./wall_rotator.sh --once   # rotate once and exit (useful for testing)
#   ./wall_rotator.sh --help
#
# Environment overrides:
#   WALL_ROTATOR_INTERVAL          seconds between rotations (default: 300)
#   WALL_ROTATOR_RESOLUTION        Wallhaven minimum resolution (default: 1920x1080)
#   WALL_ROTATOR_MAX_CACHE_FILES   cached downloads to keep (default: 40)
#   WALL_ROTATOR_FAVORITE_CHANCE   % chance to pick a favorite while online (default: 30)
#   WALL_ROTATOR_CACHE_DIR         download cache (default: ~/.config/hypr/wall_cache)
#   WALL_ROTATOR_LOG               log file (default: ~/.config/hypr/wall_rotator.log)

set -u

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
CACHE_DIR="${WALL_ROTATOR_CACHE_DIR:-$CONFIG_DIR/wall_cache}"
LOG_FILE="${WALL_ROTATOR_LOG:-$CONFIG_DIR/wall_rotator.log}"
INTERVAL="${WALL_ROTATOR_INTERVAL:-300}"
MAX_CACHE_FILES="${WALL_ROTATOR_MAX_CACHE_FILES:-40}"
RESOLUTION="${WALL_ROTATOR_RESOLUTION:-1920x1080}"
FAVORITE_CHANCE="${WALL_ROTATOR_FAVORITE_CHANCE:-30}"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=wall_fav_lib.sh
source "$SCRIPT_DIR/wall_fav_lib.sh"

usage() {
    cat <<'EOF'
Usage: wall_rotator.sh [--once|--help]

  (no option)  rotate forever, every WALL_ROTATOR_INTERVAL seconds
  --once       rotate once and exit (useful for testing)
  --help       show this help

Environment:
  WALL_ROTATOR_INTERVAL         seconds between rotations (default: 300)
  WALL_ROTATOR_RESOLUTION       Wallhaven minimum resolution (default: 1920x1080)
  WALL_ROTATOR_MAX_CACHE_FILES  cached downloads to keep (default: 40)
  WALL_ROTATOR_FAVORITE_CHANCE  % chance to pick a favorite while online (default: 30)
  WALL_ROTATOR_CACHE_DIR        download cache (default: ~/.config/hypr/wall_cache)
  WALL_ROTATOR_LOG              log file (default: ~/.config/hypr/wall_rotator.log)
EOF
}

ONCE=0
case "${1:-}" in
    --once) ONCE=1 ;;
    -h|--help) usage; exit 0 ;;
    "") ;;
    *)
        echo "Unknown option: $1" >&2
        usage >&2
        exit 2
        ;;
esac

# Fail early with an actionable message instead of silently doing nothing.
missing=0
for cmd in curl jq swaybg; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "wall_rotator: missing required command: $cmd" >&2
        missing=1
    fi
done
if [ "$missing" -ne 0 ]; then
    echo "Install the dependencies first (see README.md or run scripts/doctor.sh)." >&2
    exit 1
fi

mkdir -p -- "$CACHE_DIR" "$(dirname -- "$LOG_FILE")"

# Trap SIGUSR1 to force-change the wallpaper instantly.
trap 'echo "Forcing wallpaper change..."' USR1

# Function to check internet connection.
is_online() {
    curl -s --connect-timeout 3 -I "https://wallhaven.cc" >/dev/null
}

# Function to log rotation events.
log_rotation() {
    local status="$1"
    local strategy="$2"
    local wall_path="$3"
    echo "$(date '+%Y-%m-%d %H:%M:%S') | Status: $status | Strategy: $strategy | Wallpaper: $(basename "$wall_path")" >> "$LOG_FILE"

    # Keep the log file size capped at 100 lines.
    if [ -f "$LOG_FILE" ] && [ "$(wc -l < "$LOG_FILE")" -gt 150 ]; then
        tail -n 100 "$LOG_FILE" > "${LOG_FILE}.tmp" && mv "${LOG_FILE}.tmp" "$LOG_FILE"
    fi
}

# Function to fetch and download a random wallpaper from Wallhaven with high quality filters.
download_random_wallpaper() {
    # Randomly decide query strategy:
    # 0 = Pure toplist (highest voted overall)
    # 1 = Curated high-aesthetic keyword search (views/toplist sorted)
    local strategy=$((RANDOM % 2))

    # List of cool, high-aesthetic keywords.
    local keywords=("minimalist" "cyberpunk" "space" "pixel art" "synthwave" "vector" "landscape" "nature" "cityscape" "abstract" "futuristic" "illustration" "dark")
    local rand_keyword="${keywords[RANDOM % ${#keywords[@]}]}"
    # URL-encode the keyword; raw spaces make curl reject the request.
    local rand_keyword_enc
    rand_keyword_enc=$(printf '%s' "$rand_keyword" | jq -sRr @uri)

    # List of toplist time ranges.
    local ranges=("1w" "1M" "3M" "6M" "1y")
    local rand_range="${ranges[RANDOM % ${#ranges[@]}]}"

    # Random page to ensure we get a wide variety of top results (each page has 24 items).
    local rand_page=$((1 + RANDOM % 12))

    local api_url
    if [ "$strategy" -eq 0 ]; then
        # Pure top list for absolute highest community-rated quality.
        # Alternate categories: 100 (General only), 110 (General + Anime), 010 (Anime only).
        local cats=("100" "110" "010")
        local rand_cat="${cats[RANDOM % ${#cats[@]}]}"
        api_url="https://wallhaven.cc/api/v1/search?sorting=toplist&topRange=${rand_range}&categories=${rand_cat}&purity=100&atleast=${RESOLUTION}&page=${rand_page}"
    else
        # Curated aesthetic keyword search, sorted by high popularity metrics.
        local sorts=("toplist" "views" "favorites")
        local rand_sort="${sorts[RANDOM % ${#sorts[@]}]}"
        api_url="https://wallhaven.cc/api/v1/search?q=${rand_keyword_enc}&sorting=${rand_sort}&purity=100&atleast=${RESOLUTION}&page=${rand_page}"
    fi

    # Fetch API response.
    local response
    response=$(curl -s --connect-timeout 6 --max-time 20 "$api_url")

    # Check data array length.
    local length
    length=$(echo "$response" | jq '.data | length' 2>/dev/null)

    # If the page was out of bounds, fallback to page 1.
    if [ -z "$length" ] || [ "$length" -eq 0 ]; then
        api_url=$(echo "$api_url" | sed 's/page=[0-9]*/page=1/')
        response=$(curl -s --connect-timeout 6 --max-time 20 "$api_url")
        length=$(echo "$response" | jq '.data | length' 2>/dev/null)
    fi

    if [ -n "$length" ] && [ "$length" -gt 0 ]; then
        # Pick a random image index from the results.
        local rand_idx=$((RANDOM % length))
        local img_url
        img_url=$(echo "$response" | jq -r ".data[${rand_idx}].path" 2>/dev/null)

        if [ -n "$img_url" ] && [ "$img_url" != "null" ]; then
            local img_name
            img_name=$(basename "$img_url")
            local dest_path="$CACHE_DIR/$img_name"

            # Download if it doesn't exist.
            if [ ! -f "$dest_path" ]; then
                local tmp_path="${dest_path}.part"
                if curl -fsS --connect-timeout 10 -o "$tmp_path" "$img_url" && [ -s "$tmp_path" ]; then
                    mv -- "$tmp_path" "$dest_path"
                    echo "$dest_path"
                    return 0
                fi
                rm -f -- "$tmp_path"
            else
                echo "$dest_path"
                return 0
            fi
        fi
    fi
    return 1
}

# Function to prune old wallpapers to keep disk usage in check.
prune_cache() {
    local count
    count=$(find "$CACHE_DIR" -type f \( -name "*.jpg" -o -name "*.jpeg" -o -name "*.png" \) 2>/dev/null | wc -l)
    if [ "$count" -gt "$MAX_CACHE_FILES" ]; then
        # Find oldest files and delete them.
        find "$CACHE_DIR" -type f \( -name "*.jpg" -o -name "*.jpeg" -o -name "*.png" \) -printf '%T@ %p\n' 2>/dev/null | \
            sort -n | head -n "$((count - MAX_CACHE_FILES))" | cut -d' ' -f2- | while read -r old_file; do
            rm -f "$old_file"
        done
    fi
}

# Function to get the next wallpaper from a playlist sequentially (preventing repeat bias).
get_next_from_playlist() {
    local dir="$1"
    local playlist="$dir/.playlist"
    local playlist_total="$dir/.playlist_total"
    local wall=""

    # Count actual wallpaper files in the directory.
    local file_count
    file_count=$(find "$dir" -maxdepth 1 -type f \( -name "*.jpg" -o -name "*.jpeg" -o -name "*.png" \) 2>/dev/null | wc -l)

    if [ "$file_count" -eq 0 ]; then
        # Clean up tracking files if folder is empty.
        rm -f "$playlist" "$playlist_total"
        return 1
    fi

    # Read count of lines in current playlist.
    local playlist_count=0
    if [ -f "$playlist" ]; then
        playlist_count=$(wc -l < "$playlist")
    fi

    # Read the total files count at the time the playlist was generated.
    local tracked_count=0
    if [ -f "$playlist_total" ]; then
        tracked_count=$(cat "$playlist_total" 2>/dev/null)
    fi

    # Regenerate playlist if:
    # 1. Playlist file doesn't exist
    # 2. Playlist is empty
    # 3. The actual directory file count has changed since last generation (files added or deleted)
    if [ ! -f "$playlist" ] || [ "$playlist_count" -eq 0 ] || [ "$file_count" -ne "$tracked_count" ]; then
        find "$dir" -maxdepth 1 -type f \( -name "*.jpg" -o -name "*.jpeg" -o -name "*.png" \) 2>/dev/null | shuf > "$playlist"
        echo "$file_count" > "$playlist_total"
    fi

    # Read the top wallpaper from the playlist.
    wall=$(head -n 1 "$playlist")

    # If the wallpaper file no longer exists, remove it from playlist and fetch next.
    if [ ! -f "$wall" ]; then
        sed -i '1d' "$playlist"
        get_next_from_playlist "$dir"
        return $?
    fi

    # Remove the selected wallpaper from the playlist so it isn't repeated.
    sed -i '1d' "$playlist"

    echo "$wall"
    return 0
}

while true; do
    WALL=""
    STATUS="Offline"
    STRATEGY="Local Cache"

    # 30% chance to select a favorited wallpaper even if online.
    use_favorite=0
    if [ "$((RANDOM % 100))" -lt "$FAVORITE_CHANCE" ]; then
        use_favorite=1
    fi

    if is_online; then
        STATUS="Online"
        if [ "$use_favorite" -eq 0 ]; then
            WALL=$(download_random_wallpaper)
            if [ -n "$WALL" ] && [ -f "$WALL" ]; then
                STRATEGY="Wallhaven API"
                prune_cache
            fi
        else
            STRATEGY="Favorites (${FAVORITE_CHANCE}% Online Roll)"
        fi
    else
        STATUS="Offline"
        STRATEGY="Offline Fallback"
    fi

    # Fallback to local files if offline, download failed, or we rolled for a favorite.
    if [ -z "$WALL" ] || [ ! -f "$WALL" ]; then
        fav_dir=$(wall_fav_dir)
        WALL=""
        if [ -n "$fav_dir" ]; then
            WALL=$(get_next_from_playlist "$fav_dir")
        fi

        if [ -n "$WALL" ] && [ -f "$WALL" ]; then
            # Retain the "Online Roll" tag if that was the reason.
            if [ "$STRATEGY" != "Favorites (${FAVORITE_CHANCE}% Online Roll)" ]; then
                STRATEGY="Favorites Playlist"
            fi
        else
            WALL=$(get_next_from_playlist "$CACHE_DIR")
            STRATEGY="Cache Playlist"
        fi
    fi

    # Set the wallpaper.
    if [ -f "$WALL" ]; then
        pkill swaybg
        sleep 0.2
        swaybg -o "*" -i "$WALL" -m fill &
        log_rotation "$STATUS" "$STRATEGY" "$WALL"
    else
        log_rotation "$STATUS" "FAILED" "None"
    fi

    if [ "$ONCE" -eq 1 ]; then
        break
    fi

    # Sleep in background and wait for it so we can trap SIGUSR1.
    sleep "$INTERVAL" &
    wait $! || true
done
