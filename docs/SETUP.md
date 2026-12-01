# Detailed Setup

This is the long-form version of the quick start in [README.md](../README.md).

## 1. Prerequisites

| Requirement | Why |
| --- | --- |
| Hyprland (or another Wayland compositor) | The rotator needs a Wayland session |
| `bash` | Shell for all scripts |
| `curl` | Wallhaven API and image downloads |
| `jq` | Parses API JSON |
| `swaybg` | Sets the background image over `wlr-layer-shell` |
| `notify-send` (optional) | Favorite/unfavorite notifications |
| `flock` (optional) | Prevents racing favorite toggles |

Install commands:

```bash
# Arch / CachyOS / EndeavourOS
sudo pacman -S --needed bash curl jq swaybg libnotify util-linux

# Debian / Ubuntu / Linux Mint
sudo apt install bash curl jq swaybg libnotify-bin util-linux

# Fedora
sudo dnf install bash curl jq swaybg libnotify util-linux
```

`swaybg` and `hyprpaper` both claim the background. Stop `hyprpaper` before
using this setup:

```bash
pkill hyprpaper 2>/dev/null || true
# and remove/comment its exec-once line if present
```

## 2. Standard install

```bash
git clone https://github.com/pritkr/wall-rotator.git
cd wall-rotator
./install.sh --dry-run
./install.sh
```

What it does:

1. Creates `~/.config/hypr/scripts/` and installs the five scripts.
2. Copies the favorites collection to `~/.config/hypr/wall_favorites/`.
3. Copies the starter cache to `~/.config/hypr/wall_cache/`.
4. Copies `wall1`–`wall6`, `wallpaper.jpg`, and `lock_wallpaper.jpg` into
   `~/.config/hypr/` for the legacy workspace/lock scripts.
5. Leaves your Hyprland config untouched.

Options:

| Flag | Effect |
| --- | --- |
| `--no-wallpapers` | Scripts only; skip the 1.9 GB collection |
| `--favorites <dir>` | Install the collection somewhere else (also export `WALL_FAV_PRIMARY=<dir>` when starting the rotator) |
| `--force` | Overwrite existing scripts and wallpapers |
| `--dry-run` | Print actions without changing anything |
| `--systemd` | Install and start a systemd user service |

## 3. Hyprland integration

### Lua config (`hyprland.lua`)

```lua
hl.exec_cmd("~/.config/hypr/scripts/wall_rotator.sh &")
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("pkill -USR1 -f wall_rotator.sh"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("~/.config/hypr/scripts/fav_wall.sh"))
```

### Classic config (`hyprland.conf`)

```ini
exec-once = ~/.config/hypr/scripts/wall_rotator.sh
bind = SUPER, T, exec, pkill -USR1 -f wall_rotator.sh
bind = SUPER SHIFT, T, exec, ~/.config/hypr/scripts/fav_wall.sh
```

Reload Hyprland, or start the daemon manually for the current session:

```bash
~/.config/hypr/scripts/wall_rotator.sh &
```

### Optional systemd user service

```bash
./install.sh --systemd --no-wallpapers
```

This writes `~/.config/systemd/user/wall-rotator.service`, enables it, and
starts it. The service assumes the Hyprland session exports its environment to
the user manager. If the wallpaper never changes under systemd, use the
Hyprland `exec-once` method instead — it is the most reliable option on
Wayland.

## 4. Multi-monitor and high-DPI

- `swaybg -o "*"` applies the same image to every output.
- To use different images per output, run separate `swaybg` commands or use a
  per-output wrapper. The bundled scripts intentionally keep one image for all
  outputs.
- For 1440p/4K panels, raise the Wallhaven filter so downloads are not
  upscaled:

  ```bash
  WALL_ROTATOR_RESOLUTION=2560x1440 ~/.config/hypr/scripts/wall_rotator.sh &
  ```

  or set it permanently in the systemd unit / Hyprland `exec-once` line.
- The bundled collection contains mixed resolutions; `swaybg -m fill` crops to
  fill the screen without letterboxing.

## 5. External-drive favorites (optional)

If your main collection lives on an external drive, make the primary favorites
path a symlink:

```bash
mv ~/.config/hypr/wall_favorites /path/to/drive/wall_favorites
ln -s /path/to/drive/wall_favorites ~/.config/hypr/wall_favorites
```

When the drive is unmounted, the symlink dangles. `wall_fav_lib.sh` detects
that, saves new favorites to `wall_favorites_local`, and merges them into the
primary directory the next time it is writable. Unfavoriting also removes the
local fallback copy, so an image does not reappear after remounting.

## 6. Configuration reference

```bash
WALL_ROTATOR_INTERVAL=600 \
WALL_ROTATOR_RESOLUTION=2560x1440 \
WALL_ROTATOR_MAX_CACHE_FILES=60 \
WALL_ROTATOR_FAVORITE_CHANCE=50 \
~/.config/hypr/scripts/wall_rotator.sh &
```

| Variable | Default | Notes |
| --- | --- | --- |
| `WALL_ROTATOR_INTERVAL` | `300` | Minimum useful value is ~30 s |
| `WALL_ROTATOR_RESOLUTION` | `1920x1080` | Wallhaven `atleast` filter |
| `WALL_ROTATOR_MAX_CACHE_FILES` | `40` | Disk usage ≈ count × average image size |
| `WALL_ROTATOR_FAVORITE_CHANCE` | `30` | `0` = always online, `100` = always favorites |
| `WALL_ROTATOR_CACHE_DIR` | `~/.config/hypr/wall_cache` | Must be writable |
| `WALL_ROTATOR_LOG` | `~/.config/hypr/wall_rotator.log` | Parent directory must exist |
| `WALL_FAV_PRIMARY` | `~/.config/hypr/wall_favorites` | Primary collection |
| `WALL_FAV_FALLBACK` | `~/.config/hypr/wall_favorites_local` | Used when primary is unavailable |

Path defaults respect `XDG_CONFIG_HOME`.

## 7. Verification

```bash
# Syntax-only checks (no display required)
bash -n ~/.config/hypr/scripts/wall_rotator.sh
bash -n ~/.config/hypr/scripts/wall_fav_lib.sh
bash -n ~/.config/hypr/scripts/fav_wall.sh

# Functional check: rotate once, then inspect the log
~/.config/hypr/scripts/wall_rotator.sh --once
tail -n 3 ~/.config/hypr/wall_rotator.log

# Full installation report
~/.config/hypr/scripts/doctor.sh
```

The log should show `Status: Online` or `Status: Offline` and one of
`Wallhaven API`, `Favorites Playlist`, `Cache Playlist`, or `FAILED`.

## 8. Updating

```bash
cd wall-rotator
git pull
./install.sh --force          # update scripts + wallpapers
# or
./install.sh --force --no-wallpapers
```

`--force` overwrites scripts. For wallpapers, `--force` also overwrites files
with the same name; it never deletes extra images you added.

## 9. Uninstall

```bash
pkill -f wall_rotator.sh
rm -f ~/.config/hypr/scripts/{wall_rotator.sh,wall_fav_lib.sh,fav_wall.sh,download_wall.sh,doctor.sh}
```

Remove the Hyprland `exec-once`/keybind lines and, if desired, delete
`~/.config/hypr/wall_favorites` and `~/.config/hypr/wall_cache`. The installer
never deletes your wallpapers.
