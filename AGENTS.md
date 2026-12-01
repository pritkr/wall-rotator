# AGENTS.md

Instructions for AI coding agents that need to install, verify, or modify this
repository. Humans should read [README.md](README.md) instead.

## Mission

Set up a working Hyprland/Wayland wallpaper rotator with the bundled collection,
without destroying the user's existing wallpapers or Hyprland configuration.

## Hard rules

1. **Do not delete or overwrite user files.** `install.sh` is non-destructive by
   default. Only use `--force` when the user explicitly asks.
2. **Do not re-encode, resize, rename, or move the bundled wallpapers.** They are
   already curated; the filenames are referenced by playlists.
3. **Do not commit runtime state.** `.playlist`, `.playlist_total`,
   `wall_rotator.log`, and `.fav_wall.lock` are generated locally and are
   git-ignored.
4. **Do not run the daemon in a loop in CI.** `wall_rotator.sh --once` is the
   only safe automated check, and it still changes the wallpaper of the current
   Wayland session.
5. **Do not edit `~/.config/hypr/hyprland.conf` or `hyprland.lua` silently.**
   Show the user the snippet and let them merge it, unless they asked you to
   apply it.
6. **`swaybg` and `hyprpaper` conflict.** The rotator uses `swaybg`; stop
   `hyprpaper` before testing.

## Golden path (fresh Linux machine)

```bash
# 1. Inspect the machine
uname -a
echo "XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-$HOME/.config}"
command -v hyprctl swaybg curl jq flock notify-send

# 2. Install missing dependencies (pick the matching package manager)
# Arch:    sudo pacman -S --needed bash curl jq swaybg libnotify util-linux
# Debian:  sudo apt install bash curl jq swaybg libnotify-bin util-linux
# Fedora:  sudo dnf install bash curl jq swaybg libnotify util-linux

# 3. Preview and install
cd wall-rotator
./install.sh --dry-run
./install.sh                    # add --no-wallpapers if disk < ~3 GB

# 4. Start in the current graphical session
~/.config/hypr/scripts/wall_rotator.sh &

# 5. Verify
~/.config/hypr/scripts/doctor.sh
tail -n 5 ~/.config/hypr/wall_rotator.log
```

Then add the `exec-once` and keybinds from `config/hyprland.lua.snippet` or
`config/hyprland.conf.snippet` to the user's Hyprland config.

## Verification checklist

Run these before reporting success:

```bash
bash -n scripts/wall_rotator.sh scripts/wall_fav_lib.sh scripts/fav_wall.sh \
         scripts/download_wall.sh scripts/doctor.sh install.sh

command -v shellcheck >/dev/null && \
  shellcheck -x scripts/*.sh install.sh

./install.sh --dry-run                 # must exit 0
~/.config/hypr/scripts/doctor.sh       # 0 failures; warnings are acceptable
~/.config/hypr/scripts/wall_rotator.sh --once
tail -n 1 ~/.config/hypr/wall_rotator.log   # a recent "Status: ..." line
```

Expected log shape:

```
2026-12-01 21:33:31 | Status: Online | Strategy: Wallhaven API | Wallpaper: wallhaven-exdqpo.jpg
```

## File map

| Path | Role |
| --- | --- |
| `scripts/wall_rotator.sh` | Main loop: online check → Wallhaven or favorites → swaybg |
| `scripts/wall_fav_lib.sh` | Required; resolves primary/fallback favorites dirs |
| `scripts/fav_wall.sh` | Reads the active `swaybg` args, copies/removes the favorite |
| `scripts/download_wall.sh` | Fetches a specific Wallhaven image into favorites |
| `scripts/doctor.sh` | Read-only installation checker |
| `install.sh` | Copies scripts and wallpapers into `~/.config/hypr` |
| `wallpapers/*` | 488 images, ~1.9 GB; do not modify |
| `extras/*` | Legacy hyprpaper scripts, not installed by `install.sh` |

## Behavior contract

- Rotation interval: `WALL_ROTATOR_INTERVAL`, default 300 s.
- Wallhaven minimum resolution: `WALL_ROTATOR_RESOLUTION`, default 1920x1080.
- 30% of online rotations pick from favorites instead of downloading.
- If Wallhaven fails or the machine is offline, favorites are used.
- If favorites are empty, the download cache is used.
- Favorites are played without repeats until `.playlist` is exhausted, then it
  is reshuffled.
- `.playlist` is regenerated whenever the number of image files changes.
- If the primary favorites directory is a dangling symlink (unmounted external
  drive), the fallback directory is used and merged back later.

## Common failures

| Failure | Cause | Fix |
| --- | --- | --- |
| `missing required command: jq` | Minimal distro install | Install `jq` |
| `swaybg: command not found` | No background daemon | Install `swaybg`, stop `hyprpaper` |
| No wallpaper changes | Daemon not running, or `hyprpaper` owns the background | `pkill hyprpaper`, start daemon |
| Favorites folder empty | Installed with `--no-wallpapers` | Copy from `wallpapers/favorites/` |
| Keybind does nothing | Wrong config syntax or daemon not running | Check `pgrep -f wall_rotator.sh` |
| `pkill -USR1` matches nothing | Process started under a different name | Use `pkill -USR1 -f wall_rotator.sh` |
| Systemd unit cannot see Wayland | Unit lacks session env | Prefer Hyprland `exec-once` |

More detail: [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).
