# Wall Rotator

A self-contained wallpaper rotation setup for **Hyprland / Wayland**, built around
`wall_rotator.sh`. It mixes fresh high-rated [Wallhaven](https://wallhaven.cc) images
with your own favorites, works offline, and never repeats a favorite until the
whole folder has been shown.

The repository also ships the full wallpaper collection used by this setup:
**480 wallpapers** (plus workspace and lock-screen images), ready to clone and use.

```
Online?  ──yes──►  70% Wallhaven API  ──►  download, prune cache, display
   │               30% favorites playlist
   └──no───►  favorites playlist  ──empty/failed──►  cache playlist
```

## Features

- **Online rotation** — random Wallhaven toplist and curated keyword searches
  (`minimalist`, `cyberpunk`, `space`, `nature`, `synthwave`, …).
- **Offline-first favorites** — a shuffled `.playlist` plays every favorite once
  before repeating anything.
- **30% favorite roll while online** — keeps your personal collection in the mix
  even when the network is available.
- **Force rotate** with `SIGUSR1` (`SUPER + T` by default).
- **Favorite/unfavorite the current wallpaper** (`SUPER + SHIFT + T`).
- **Cache pruning** — keeps the newest 40 downloads by default.
- **Capped log** — last 100 rotation events in `wall_rotator.log`.
- **Offload-drive aware** — if the favorites symlink points to an unmounted
  drive, saves go to a local fallback folder and merge back automatically later.

## Repository layout

```
wall-rotator/
├── README.md                     # this file (humans)
├── AGENTS.md                     # bootstrap instructions for coding agents
├── LICENSE                       # MIT for the scripts
├── install.sh                    # one-command installer
├── config/
│   ├── hyprland.conf.snippet     # classic Hyprland config
│   ├── hyprland.lua.snippet      # Lua-style Hyprland config
│   ├── hyprlock.snippet.conf     # lock-screen wallpaper
│   └── wall-rotator.service      # optional systemd user unit
├── docs/
│   ├── SETUP.md                  # detailed and manual setup
│   ├── ARCHITECTURE.md           # how the rotation loop works
│   └── TROUBLESHOOTING.md        # failure modes and fixes
├── scripts/
│   ├── wall_rotator.sh           # main daemon
│   ├── wall_fav_lib.sh           # shared favorites-directory handling
│   ├── fav_wall.sh               # favorite/unfavorite current wallpaper
│   ├── download_wall.sh          # add specific Wallhaven images
│   └── doctor.sh                 # installation checker
├── extras/                       # legacy hyprpaper-based scripts (optional)
└── wallpapers/
    ├── favorites/                # 440 curated wallpapers (used by the rotator)
    ├── cache/                    # 40 Wallhaven downloads (starter cache)
    ├── workspaces/               # wall1–wall6 + wallpaper.jpg
    ├── lock/                     # lock_wallpaper.jpg
    └── README.md                 # collection notes and attribution
```

## Requirements

- Hyprland or another Wayland compositor
- `bash`, `curl`, `jq`, `swaybg`
- Optional: `libnotify` (`notify-send`), `util-linux` (`flock`)

`swaybg` is the background daemon used by the rotator. Do **not** run
`hyprpaper` at the same time — both try to own the background.

<details>
<summary>Install commands by distro</summary>

```bash
# Arch / CachyOS / EndeavourOS
sudo pacman -S --needed bash curl jq swaybg libnotify util-linux

# Debian / Ubuntu / Linux Mint
sudo apt install bash curl jq swaybg libnotify-bin util-linux

# Fedora
sudo dnf install bash curl jq swaybg libnotify util-linux
```

</details>

## Quick start

```bash
git clone https://github.com/pritkr/wall-rotator.git
cd wall-rotator

./install.sh --dry-run     # inspect what will happen
./install.sh               # install scripts + 1.9 GB of wallpapers
```

Prefer scripts only?

```bash
./install.sh --no-wallpapers
```

The installer is non-destructive: existing scripts and wallpapers are skipped
unless you pass `--force`.

### Start with Hyprland

For a Lua-style config (`~/.config/hypr/hyprland.lua`), merge in:

```lua
hl.exec_cmd("~/.config/hypr/scripts/wall_rotator.sh &")
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("pkill -USR1 -f wall_rotator.sh"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("~/.config/hypr/scripts/fav_wall.sh"))
```

For a classic config (`~/.config/hypr/hyprland.conf`):

```ini
exec-once = ~/.config/hypr/scripts/wall_rotator.sh
bind = SUPER, T, exec, pkill -USR1 -f wall_rotator.sh
bind = SUPER SHIFT, T, exec, ~/.config/hypr/scripts/fav_wall.sh
```

Then either reload Hyprland or start it immediately:

```bash
~/.config/hypr/scripts/wall_rotator.sh &
```

### Verify

```bash
~/.config/hypr/scripts/wall_rotator.sh --once   # one rotation, then exit
~/.config/hypr/scripts/doctor.sh                # deps, paths, daemon, log
tail -n 5 ~/.config/hypr/wall_rotator.log
```

## Usage

| Action | Command / keybind |
| --- | --- |
| Start daemon | `~/.config/hypr/scripts/wall_rotator.sh &` |
| Stop daemon | `pkill -f wall_rotator.sh` |
| Force next wallpaper | `SUPER + T` (sends `SIGUSR1`) |
| Favorite / unfavorite current | `SUPER + SHIFT + T` |
| Rotate once, then exit | `~/.config/hypr/scripts/wall_rotator.sh --once` |
| Add a specific Wallhaven image | `~/.config/hypr/scripts/download_wall.sh https://wallhaven.cc/w/abc123` |
| Check installation | `~/.config/hypr/scripts/doctor.sh` |

## Configuration

All settings are environment variables, so you can override them in your
Hyprland `exec-once` line or the systemd unit:

```bash
WALL_ROTATOR_INTERVAL=600 \
WALL_ROTATOR_RESOLUTION=2560x1440 \
~/.config/hypr/scripts/wall_rotator.sh &
```

| Variable | Default | Meaning |
| --- | --- | --- |
| `WALL_ROTATOR_INTERVAL` | `300` | Seconds between rotations |
| `WALL_ROTATOR_RESOLUTION` | `1920x1080` | Minimum Wallhaven resolution (`atleast=`) |
| `WALL_ROTATOR_MAX_CACHE_FILES` | `40` | Cached downloads kept on disk |
| `WALL_ROTATOR_FAVORITE_CHANCE` | `30` | % chance to pick a favorite while online |
| `WALL_ROTATOR_CACHE_DIR` | `~/.config/hypr/wall_cache` | Download cache |
| `WALL_ROTATOR_LOG` | `~/.config/hypr/wall_rotator.log` | Rotation log |
| `WALL_FAV_PRIMARY` | `~/.config/hypr/wall_favorites` | Primary favorites folder |
| `WALL_FAV_FALLBACK` | `~/.config/hypr/wall_favorites_local` | Offline fallback folder |

The script works with any `XDG_CONFIG_HOME`, not just `~/.config`.

## Adding wallpapers

The simplest way is to drop images into the favorites folder:

```bash
cp ~/Pictures/my-wallpaper.jpg ~/.config/hypr/wall_favorites/
```

The `.playlist` is regenerated automatically whenever the file count changes,
so new images are picked up on the next rotation. Supported formats: `jpg`,
`jpeg`, `png`.

Or add a specific Wallhaven image by URL or ID:

```bash
~/.config/hypr/scripts/download_wall.sh https://wallhaven.cc/w/gwq9dq
~/.config/hypr/scripts/download_wall.sh gwq9dq
```

If `~/.config/hypr/wall_favorites` is a symlink to an unmounted external drive,
saves go to `wall_favorites_local` instead. The next time the primary folder is
writable, files are merged back automatically.

## Wallpaper collection

| Folder | Count | Purpose |
| --- | --- | --- |
| `wallpapers/favorites/` | 440 | Main collection, played by the rotator |
| `wallpapers/cache/` | 40 | Starter Wallhaven download cache |
| `wallpapers/workspaces/` | 7 | `wall1`–`wall6` + `wallpaper.jpg` for workspace scripts |
| `wallpapers/lock/` | 1 | Lock-screen image |

Total: **488 images, ~1.9 GB**. One exact duplicate pair in the source
collection was removed. See [wallpapers/README.md](wallpapers/README.md) for
attribution and licensing.

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| Black/static background | Make sure `hyprpaper` is not running (`pkill hyprpaper`); check `doctor.sh` |
| No new images | Check the log and `curl -I https://wallhaven.cc`; `jq` must be installed |
| Favorites never rotate | Check permissions and whether the favorites symlink is dangling |
| Keybind does nothing | The daemon must be running; verify with `pgrep -f wall_rotator.sh` |
| Notifications missing | Install `libnotify`; notifications are optional |
| systemd unit can't reach Wayland | Use `exec-once` in Hyprland instead; see `docs/SETUP.md` |

Full guide: [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Manual installation

```bash
# Scripts
mkdir -p ~/.config/hypr/scripts
cp scripts/*.sh ~/.config/hypr/scripts/
chmod +x ~/.config/hypr/scripts/*.sh

# Wallpapers
mkdir -p ~/.config/hypr/wall_favorites ~/.config/hypr/wall_cache
cp -n wallpapers/favorites/* ~/.config/hypr/wall_favorites/
cp -n wallpapers/cache/*     ~/.config/hypr/wall_cache/
cp -n wallpapers/workspaces/* ~/.config/hypr/
cp -n wallpapers/lock/lock_wallpaper.jpg ~/.config/hypr/
```

Then add the `exec-once` and keybind lines above. See
[docs/SETUP.md](docs/SETUP.md) for systemd, 4K, multi-monitor, and migration
notes.

## Uninstall

```bash
pkill -f wall_rotator.sh
rm -f ~/.config/hypr/scripts/{wall_rotator.sh,wall_fav_lib.sh,fav_wall.sh,download_wall.sh,doctor.sh}
```

Wallpapers are intentionally **not** deleted by the uninstall commands above.
Remove `~/.config/hypr/wall_favorites` yourself only if you want to delete the
collection.

## License and credits

The scripts in this repository are released under the [MIT License](LICENSE).

The wallpapers are a personal collection gathered from Wallhaven and other
sources. They remain the property of their original authors; **no license is
granted for the images**. If you own an image and want it removed, open an
issue and it will be taken down.
