#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=wall_fav_lib.sh
source "$SCRIPT_DIR/wall_fav_lib.sh"

FAV_DIR=$(wall_fav_dir) || {
    echo "Error: no writable favorites directory."
    exit 1
}

if [ "$#" -eq 0 ]; then
    echo "Usage: $0 <wallhaven-url1> [wallhaven-url2] ..."
    exit 1
fi

for url in "$@"; do
    # Extract the ID from the URL (e.g. gwq9dq from https://wallhaven.cc/w/gwq9dq)
    id=$(echo "$url" | sed -n 's|.*/w/\([^/?#]*\).*|\1|p')
    
    if [ -z "$id" ]; then
        # Check if they passed the ID directly (alphanumeric string)
        if [[ "$url" =~ ^[a-zA-Z0-9]+$ ]]; then
            id="$url"
        else
            echo "Error: Could not parse Wallhaven ID from: $url"
            continue
        fi
    fi
    
    echo "Fetching metadata for wallpaper ID: $id..."
    api_url="https://wallhaven.cc/api/v1/w/$id"
    response=$(curl -s "$api_url")
    
    img_url=$(echo "$response" | jq -r '.data.path' 2>/dev/null)
    
    if [ -z "$img_url" ] || [ "$img_url" = "null" ]; then
        echo "Error: Could not retrieve image path for ID: $id (verify if the ID/URL is valid)"
        continue
    fi
    
    filename=$(basename "$img_url")
    dest="$FAV_DIR/$filename"
    
    echo "Downloading from $img_url..."
    if curl -L -s -o "$dest" "$img_url"; then
        echo "Successfully downloaded $filename!"
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -u normal -t 2500 "Wallpaper Rotator" "Downloaded & favorited:\n$filename"
        fi
    else
        echo "Error: Failed to download $img_url"
    fi
done
