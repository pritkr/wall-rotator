#!/usr/bin/env bash
#
# install.sh - install the wallpaper rotator into ~/.config/hypr.
#
# The installer is deliberately non-destructive: existing scripts are skipped
# unless --force is given, and existing wallpapers are never overwritten unless
# --force is given. Use --dry-run to see every action first.

set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
SCRIPTS_DIR="$CONFIG_DIR/scripts"
SYSTEMD_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
FAV_DIR="$CONFIG_DIR/wall_favorites"
CACHE_DIR="${WALL_ROTATOR_CACHE_DIR:-$CONFIG_DIR/wall_cache}"

WITH_WALLPAPERS=1
FORCE=0
DRY_RUN=0
USE_SYSTEMD=0

usage() {
    cat <<'EOF'
Usage: ./install.sh [options]

Options:
  --no-wallpapers       Install scripts only; do not copy the bundled collection
  --favorites <dir>     Copy favorites into <dir> (default: ~/.config/hypr/wall_favorites)
  --force               Overwrite existing scripts and wallpapers
  --dry-run             Print actions without changing anything
  --systemd             Install and enable a systemd user service
  -h, --help            Show this help

The default install copies 1.9 GB of wallpapers. To skip that, use
--no-wallpapers. Re-running the installer is safe: existing files are kept
unless --force is passed.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --no-wallpapers) WITH_WALLPAPERS=0 ;;
        --force) FORCE=1 ;;
        --dry-run) DRY_RUN=1 ;;
        --systemd) USE_SYSTEMD=1 ;;
        --favorites)
            [ "$#" -ge 2 ] || { echo "error: --favorites needs a directory" >&2; exit 2; }
            FAV_DIR="$2"
            shift
            ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

run() {
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '  [dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

say() { printf '%s\n' "$*"; }

say "wall-rotator installer"
say "  repo:      $REPO_DIR"
say "  config:    $CONFIG_DIR"
say "  favorites: $FAV_DIR"
say "  cache:     $CACHE_DIR"
say ""

# --- dependency check -------------------------------------------------------
REQUIRED=(bash curl jq swaybg)
RECOMMENDED=(flock notify-send)
missing=0

for cmd in "${REQUIRED[@]}"; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        say "  missing required: $cmd"
        missing=1
    fi
done

for cmd in "${RECOMMENDED[@]}"; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        say "  missing recommended (optional): $cmd"
    fi
done

if [ "$missing" -ne 0 ]; then
    cat >&2 <<'EOF'

Install the required packages, then re-run ./install.sh:

  Arch:    sudo pacman -S --needed bash curl jq swaybg libnotify util-linux
  Debian:  sudo apt install bash curl jq swaybg libnotify-bin util-linux
  Fedora:  sudo dnf install bash curl jq swaybg libnotify util-linux

swaybg is the Wayland background daemon; hyprpaper will conflict with it.
EOF
    exit 1
fi

# --- scripts ----------------------------------------------------------------
say "Installing scripts..."
run mkdir -p "$SCRIPTS_DIR"

install_script() {
    local src="$1"
    local dest="$SCRIPTS_DIR/$(basename "$1")"
    if [ -e "$dest" ] && [ "$FORCE" -ne 1 ]; then
        say "  skip (exists): $dest"
    else
        run install -Dm755 "$src" "$dest"
    fi
}

for script in wall_rotator.sh wall_fav_lib.sh fav_wall.sh download_wall.sh doctor.sh; do
    install_script "$REPO_DIR/scripts/$script"
done

# --- wallpapers -------------------------------------------------------------
# A dangling symlink (usually an unmounted offload drive) cannot receive
# files. Mirror wall_fav_lib.sh and use the local fallback instead.
if [ -L "$FAV_DIR" ] && [ ! -d "$FAV_DIR" ]; then
    say "Warning: $FAV_DIR is a dangling symlink (offload drive not mounted)."
    say "         Using $CONFIG_DIR/wall_favorites_local instead."
    FAV_DIR="$CONFIG_DIR/wall_favorites_local"
fi

if [ "$WITH_WALLPAPERS" -eq 1 ]; then
    say "Installing wallpapers (about 1.9 GB; use --no-wallpapers to skip)..."
    run mkdir -p "$FAV_DIR" "$CACHE_DIR"

    if [ "$FORCE" -eq 1 ]; then
        run cp -a "$REPO_DIR/wallpapers/favorites/." "$FAV_DIR/"
        run cp -a "$REPO_DIR/wallpapers/cache/." "$CACHE_DIR/"
        run cp -a "$REPO_DIR/wallpapers/workspaces/." "$CONFIG_DIR/"
        run cp -a "$REPO_DIR/wallpapers/lock/lock_wallpaper.jpg" "$CONFIG_DIR/lock_wallpaper.jpg"
    else
        run cp -an "$REPO_DIR/wallpapers/favorites/." "$FAV_DIR/"
        run cp -an "$REPO_DIR/wallpapers/cache/." "$CACHE_DIR/"
        run cp -an "$REPO_DIR/wallpapers/workspaces/." "$CONFIG_DIR/"
        run cp -an "$REPO_DIR/wallpapers/lock/lock_wallpaper.jpg" "$CONFIG_DIR/lock_wallpaper.jpg"
    fi

    fav_count=$(find "$FAV_DIR" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) 2>/dev/null | wc -l)
    say "  favorites now: $fav_count images in $FAV_DIR"
else
    say "Skipping wallpapers (--no-wallpapers)."
    run mkdir -p "$FAV_DIR" "$CACHE_DIR"
fi

# --- optional systemd unit --------------------------------------------------
if [ "$USE_SYSTEMD" -eq 1 ]; then
    say "Installing systemd user service..."
    run mkdir -p "$SYSTEMD_DIR"
    if [ "$DRY_RUN" -eq 1 ]; then
        say "  [dry-run] write $SYSTEMD_DIR/wall-rotator.service"
        say "  [dry-run] systemctl --user daemon-reload"
        say "  [dry-run] systemctl --user enable --now wall-rotator.service"
    else
        sed "s|@SCRIPTS_DIR@|$SCRIPTS_DIR|g" "$REPO_DIR/config/wall-rotator.service" \
            > "$SYSTEMD_DIR/wall-rotator.service"
        systemctl --user daemon-reload
        systemctl --user enable --now wall-rotator.service
    fi
fi

# --- next steps -------------------------------------------------------------
cat <<EOF

Done.

Start it now (Hyprland/Wayland session):
  $SCRIPTS_DIR/wall_rotator.sh &

Or start automatically from Hyprland:
  Lua config:        add the lines from config/hyprland.lua.snippet
  Classic config:    add the lines from config/hyprland.conf.snippet

Keybinds:
  SUPER + T          force a new wallpaper
  SUPER + SHIFT + T  favorite/unfavorite the current wallpaper

Test without waiting:
  $SCRIPTS_DIR/wall_rotator.sh --once
  $SCRIPTS_DIR/doctor.sh
EOF

if [ "$WITH_WALLPAPERS" -eq 1 ]; then
    say ""
    say "Collection installed: 480 bundled wallpapers + 7 workspace images + 1 lock wallpaper."
fi

if [ "$FAV_DIR" != "$CONFIG_DIR/wall_favorites" ]; then
    say ""
    say "Custom favorites directory in use. Start the rotator with:"
    say "  WALL_FAV_PRIMARY='$FAV_DIR' $SCRIPTS_DIR/wall_rotator.sh &"
fi
