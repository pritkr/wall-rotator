# Troubleshooting

Start with the automated checker:

```bash
~/.config/hypr/scripts/doctor.sh
```

It reports dependencies, script paths, image counts, whether the daemon and
`swaybg` are running, the active image, and the last log lines.

## The wallpaper does not change

1. Is the daemon running?

   ```bash
   pgrep -af wall_rotator.sh
   ```

2. Is `swaybg` actually displaying something?

   ```bash
   pgrep -ax swaybg
   tr '\0' '\n' < /proc/$(pgrep -xn swaybg)/cmdline
   ```

3. Is another background daemon fighting for ownership?

   ```bash
   pgrep -a hyprpaper
   pkill hyprpaper
   ```

   `hyprpaper` and `swaybg` both bind the background layer. Only one should run.

4. Check the log:

   ```bash
   tail -n 20 ~/.config/hypr/wall_rotator.log
   ```

   A `FAILED` line means both the online and local paths were empty. See
   “Favorites are empty” below.

5. Try a single rotation in the foreground:

   ```bash
   ~/.config/hypr/scripts/wall_rotator.sh --once
   ```

## `missing required command` on startup

Install the dependency named in the error:

```bash
# Arch
sudo pacman -S --needed curl jq swaybg

# Debian/Ubuntu
sudo apt install curl jq swaybg

# Fedora
sudo dnf install curl jq swaybg
```

`notify-send` and `flock` are optional but recommended.

## Favorites are empty or never rotate

```bash
find ~/.config/hypr/wall_favorites -maxdepth 1 -type f | wc -l
find ~/.config/hypr/wall_favorites_local -maxdepth 1 -type f | wc -l
```

- If both are `0`, reinstall the collection or copy images in manually.
- If `wall_favorites` is a **dangling symlink** (external drive unmounted), the
  scripts use `wall_favorites_local`. Remount the drive and they merge back.
- Check permissions:

  ```bash
  ls -ld ~/.config/hypr/wall_favorites ~/.config/hypr/wall_cache
  ```

  The user running Hyprland must be able to read the images and write the cache
  and playlist files.

- `.playlist` and `.playlist_total` are hidden state files. Deleting them
  forces a fresh shuffle on the next rotation:

  ```bash
  rm -f ~/.config/hypr/wall_favorites/.playlist \
        ~/.config/hypr/wall_favorites/.playlist_total
  ```

## No Wallhaven downloads

Check the API and JSON parser:

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://wallhaven.cc
curl -s 'https://wallhaven.cc/api/v1/search?sorting=toplist&purity=100&atleast=1920x1080&page=1' | jq '.data | length'
```

- `000` or a timeout: no internet, DNS, or firewall.
- HTTP 429: rate-limited; the script falls back to favorites automatically.
- `jq: command not found`: install `jq`.
- `length` is `0`: the page is out of bounds; the script retries page 1.

Wallhaven’s public API only needs a key for NSFW content. This setup uses
`purity=100` (SFW), so no key is required.

## `SIGUSR1` / `SUPER + T` does nothing

- The daemon must be running:

  ```bash
  pgrep -af wall_rotator.sh
  ```

- Send the signal manually:

  ```bash
  pkill -USR1 -f wall_rotator.sh
  ```

- If the process is started through a wrapper with a different command line,
  match the wrapper name instead. The keybind uses `-f`, which matches the full
  command line.

- The signal interrupts the sleep only between rotations. If an image download
  is in progress, wait for it to finish.

## Favorite toggle does nothing / no notification

```bash
~/.config/hypr/scripts/fav_wall.sh
echo $?
```

- It reads the active image from the newest `swaybg` process. If no `swaybg`
  is running, it exits with “No active wallpaper found”.
- Install `libnotify` for desktop notifications.
- A stale `.fav_wall.lock` does not need manual removal; `flock` releases the
  lock when the process exits. If a toggle hangs, check for a stuck process:

  ```bash
  fuser ~/.config/hypr/.fav_wall.lock
  ```

## Black screen after starting the rotator

- `swaybg` may have exited because the image path was deleted. Check:

  ```bash
  pgrep -ax swaybg
  tail -n 5 ~/.config/hypr/wall_rotator.log
  ```

- Confirm the image exists and is a supported format:

  ```bash
  file "$(tr '\0' '\n' < /proc/$(pgrep -xn swaybg)/cmdline | grep -A1 '^-i$' | tail -n1)"
  ```

- Set a static fallback manually:

  ```bash
  swaybg -i ~/.config/hypr/wallpaper.jpg -m fill &
  ```

- On a fresh Wayland session, make sure `WAYLAND_DISPLAY` is set. Under
  systemd, the user manager may not have it; prefer Hyprland `exec-once`.

## Systemd service starts but cannot draw

`graphical-session.target` does not always carry Wayland environment variables
into the user manager. Two options:

1. Use Hyprland `exec-once` instead (recommended).
2. Import the environment before enabling the service:

   ```bash
   systemctl --user import-environment WAYLAND_DISPLAY XDG_RUNTIME_DIR
   systemctl --user restart wall-rotator.service
   ```

Check the service:

```bash
systemctl --user status wall-rotator.service
journalctl --user -u wall-rotator.service -n 50
```

## Log grows too large

The script caps the log at 150 lines and trims it back to 100. If you see a
larger file, another process or an older copy of the script is writing to it.
Check:

```bash
wc -l ~/.config/hypr/wall_rotator.log
pgrep -af wall_rotator
```

## Duplicate or repeated images

- The playlist guarantees one pass through the folder before reshuffling.
- If two files are byte-identical, both still get a turn. Remove one:

  ```bash
  sha256sum ~/.config/hypr/wall_favorites/* | sort | uniq -w64 -d
  ```

- Adding or deleting an image changes the count and forces a reshuffle, so some
  images may repeat sooner after a collection change.

## Cache uses too much disk

Lower the cap and prune manually:

```bash
WALL_ROTATOR_MAX_CACHE_FILES=15 ~/.config/hypr/scripts/wall_rotator.sh &
# or delete the oldest files now
find ~/.config/hypr/wall_cache -type f -printf '%T@ %p\n' | sort -n | head -20
```

The running daemon prunes the cache after each successful download, not on
startup.

## Still stuck?

Collect this and open an issue:

```bash
~/.config/hypr/scripts/doctor.sh
tail -n 30 ~/.config/hypr/wall_rotator.log
hyprctl version
swaybg --help | head -n 2
```
