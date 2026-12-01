#!/usr/bin/env bash
#
# doctor.sh - check a wall-rotator installation and print actionable hints.
# Safe to run repeatedly; it only reads state (except for creating nothing).

set -u

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
SCRIPTS_DIR="$CONFIG_DIR/scripts"
FAV_DIR="${WALL_FAV_PRIMARY:-$CONFIG_DIR/wall_favorites}"
FAV_FALLBACK="${WALL_FAV_FALLBACK:-$CONFIG_DIR/wall_favorites_local}"
CACHE_DIR="${WALL_ROTATOR_CACHE_DIR:-$CONFIG_DIR/wall_cache}"
LOG_FILE="${WALL_ROTATOR_LOG:-$CONFIG_DIR/wall_rotator.log}"

PASS=0
WARN=0
FAIL=0

ok()   { PASS=$((PASS + 1)); printf '  ok    %s\n' "$*"; }
warn() { WARN=$((WARN + 1)); printf '  warn  %s\n' "$*"; }
bad()  { FAIL=$((FAIL + 1)); printf '  FAIL  %s\n' "$*"; }

echo "wall-rotator doctor"
echo

echo "Dependencies"
for cmd in bash curl jq swaybg; do
    if command -v "$cmd" >/dev/null 2>&1; then
        ok "$cmd: $(command -v "$cmd")"
    else
        bad "$cmd is missing"
    fi
done
for cmd in flock notify-send; do
    if command -v "$cmd" >/dev/null 2>&1; then
        ok "$cmd: $(command -v "$cmd")"
    else
        warn "$cmd is missing (favorite toggle / notifications may not work)"
    fi
done

echo
echo "Scripts"
for script in wall_rotator.sh wall_fav_lib.sh fav_wall.sh download_wall.sh; do
    if [ -x "$SCRIPTS_DIR/$script" ]; then
        ok "$SCRIPTS_DIR/$script"
    elif [ -f "$SCRIPTS_DIR/$script" ]; then
        warn "$SCRIPTS_DIR/$script is not executable (chmod +x)"
    else
        bad "$SCRIPTS_DIR/$script is missing"
    fi
done

echo
echo "Wallpaper directories"
for dir in "$FAV_DIR" "$FAV_FALLBACK" "$CACHE_DIR"; do
    if [ -d "$dir" ]; then
        count=$(find "$dir" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) 2>/dev/null | wc -l)
        if [ "$count" -gt 0 ]; then
            ok "$dir ($count images)"
        else
            warn "$dir exists but has no images"
        fi
    else
        if [ "$dir" = "$FAV_DIR" ] && [ -L "$dir" ]; then
            warn "$dir is a dangling symlink (offload drive unmounted?)"
        else
            warn "$dir does not exist"
        fi
    fi
done

if [ -f "$FAV_DIR/.playlist" ]; then
    ok "favorites playlist: $(wc -l < "$FAV_DIR/.playlist") entries remaining"
fi
if [ -f "$CACHE_DIR/.playlist" ]; then
    ok "cache playlist: $(wc -l < "$CACHE_DIR/.playlist") entries remaining"
fi

echo
echo "Runtime"
if pgrep -f "[w]all_rotator.sh" >/dev/null 2>&1; then
    ok "wall_rotator.sh is running (pid $(pgrep -f '[w]all_rotator.sh' | tr '\n' ' '))"
else
    warn "wall_rotator.sh is not running"
fi

if pgrep -x swaybg >/dev/null 2>&1; then
    pid=$(pgrep -xn swaybg)
    active=$(tr '\0' '\n' < "/proc/$pid/cmdline" 2>/dev/null | grep -A1 '^-i$' | tail -n1)
    if [ -n "$active" ]; then
        ok "swaybg is displaying: $active"
    else
        warn "swaybg is running but its image argument could not be read"
    fi
else
    warn "swaybg is not running"
fi

if command -v hyprctl >/dev/null 2>&1; then
    if hyprctl version >/dev/null 2>&1; then
        ok "Hyprland $(hyprctl version 2>/dev/null | head -n1 | sed 's/^Hyprland //')"
    else
        warn "hyprctl is installed but cannot reach a Hyprland instance"
    fi
fi

echo
echo "Log"
if [ -f "$LOG_FILE" ]; then
    ok "$LOG_FILE ($(wc -l < "$LOG_FILE") lines)"
    echo "  Last entries:"
    tail -n 3 "$LOG_FILE" | sed 's/^/    /'
else
    warn "$LOG_FILE does not exist yet (rotate once first)"
fi

echo
printf 'Summary: %d ok, %d warnings, %d failures\n' "$PASS" "$WARN" "$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
