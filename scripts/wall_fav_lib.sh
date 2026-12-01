#!/bin/bash

# Shared favorites-directory handling for wall_rotator.sh and fav_wall.sh.
#
# Favorites normally live in WALL_FAV_PRIMARY, which may be a symlink to an
# offload drive. When that drive is not mounted the symlink dangles, so writes
# silently fail. In that case use a local directory instead, and merge those
# files back into the primary directory once it becomes available again.
#
# Both paths can be overridden by environment variables, which makes the same
# scripts usable from a repo checkout or a non-standard XDG layout.

WALL_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
WALL_FAV_PRIMARY="${WALL_FAV_PRIMARY:-$WALL_CONFIG_DIR/wall_favorites}"
WALL_FAV_FALLBACK="${WALL_FAV_FALLBACK:-$WALL_CONFIG_DIR/wall_favorites_local}"

# Copy favorites saved while the offload drive was unavailable into the
# primary directory. Existing files are never overwritten.
wall_fav_sync_to_primary() {
    [ -d "$WALL_FAV_FALLBACK" ] || return 0
    [ -d "$WALL_FAV_PRIMARY" ] || return 0

    local src name
    for src in "$WALL_FAV_FALLBACK"/*.jpg "$WALL_FAV_FALLBACK"/*.jpeg "$WALL_FAV_FALLBACK"/*.png; do
        [ -f "$src" ] || continue
        name=${src##*/}
        if [ ! -e "$WALL_FAV_PRIMARY/$name" ]; then
            cp -- "$src" "$WALL_FAV_PRIMARY/$name" && rm -f -- "$src"
        fi
    done
}

# Print the favorites directory to use. Prefer the primary (offload) directory
# when it is actually mounted and writable; otherwise fall back to a local one.
wall_fav_dir() {
    if [ -d "$WALL_FAV_PRIMARY" ] && [ -w "$WALL_FAV_PRIMARY" ]; then
        wall_fav_sync_to_primary
        printf '%s\n' "$WALL_FAV_PRIMARY"
    else
        mkdir -p -- "$WALL_FAV_FALLBACK" || return 1
        printf '%s\n' "$WALL_FAV_FALLBACK"
    fi
}

# True when the primary favorites directory is unavailable.
wall_fav_using_fallback() {
    [ ! -d "$WALL_FAV_PRIMARY" ] || [ ! -w "$WALL_FAV_PRIMARY" ]
}
