# Legacy Scripts (Not Installed)

These are older wallpaper experiments kept for reference. `install.sh` does
**not** install them, and they are not part of the supported `wall_rotator.sh`
flow.

| Script | Notes |
| --- | --- |
| `wall_cycle.sh` | 15-minute hyprpaper keyword rotation; uses `wget`, `python3`, and restart loops |
| `wallhaven.sh` | Apply one random Wallhaven image by keyword via hyprpaper |
| `wall_updater.sh` | Refresh `wall1`–`wall6` for workspaces every 15 minutes |
| `workspace_wall.sh` | Socket listener that swaps a workspace wallpaper with `socat` |
| `workspace_wall.py` | Python version of the workspace listener |

Warnings:

- These scripts write `hyprpaper.conf` and restart `hyprpaper`. Do not run them
  while `wall_rotator.sh` is using `swaybg`; both will fight for the background.
- `workspace_wall.py` hardcodes `/run/user/1000`, which is wrong for other UIDs.
- `wall_cycle.sh` and `wallhaven.sh` overwrite `~/.config/hypr/wallpaper.jpg`
  and regenerate `hyprpaper.conf`; inspect before running.
- They need extra packages: `python3`, `wget`, `socat`, and `hyprpaper`.

If you want to revive one, copy it out of `extras/` and adapt it. The supported
setup is [scripts/wall_rotator.sh](../scripts/wall_rotator.sh).
