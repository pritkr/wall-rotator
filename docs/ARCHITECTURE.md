# How Wall Rotator Works

This document describes the runtime behavior so an agent or maintainer can
reason about changes without reading every line of bash.

## Main loop

`scripts/wall_rotator.sh` repeats one decision every
`WALL_ROTATOR_INTERVAL` seconds:

1. **Connectivity check** — `curl -I https://wallhaven.cc` with a 3 s timeout.
2. **Online path**
   - Roll `RANDOM % 100 < WALL_ROTATOR_FAVORITE_CHANCE` (default 30%).
   - If the roll succeeds, use the favorites playlist.
   - Otherwise call the Wallhaven API:
     - 50% pure toplist (`sorting=toplist`, random time range and category);
     - 50% keyword search (`minimalist`, `cyberpunk`, `space`, …) sorted by
       `toplist`, `views`, or `favorites`;
     - random page 1–12, `purity=100`, `atleast=$RESOLUTION`.
   - Download the selected image into the cache. If the page is out of bounds,
     retry page 1. Prune the oldest files down to `MAX_CACHE_FILES`.
3. **Offline / failure path** — take the next image from the favorites
   playlist. If that is empty, take the next image from the cache playlist.
4. **Display** — kill the previous `swaybg`, start a new one with
   `swaybg -o "*" -i "$WALL" -m fill`, and append one line to the log.
5. **Sleep** — sleep in the background and `wait`, so `SIGUSR1` interrupts the
   sleep and immediately starts the next iteration.

## Playlist algorithm

Favorites and cache each have two hidden state files:

- `.playlist` — shuffled absolute paths, consumed from the top;
- `.playlist_total` — file count at the time the playlist was generated.

When `get_next_from_playlist` runs:

- If the folder is empty, it removes both state files and returns failure.
- If `.playlist` is missing/empty, **or** the current image count differs from
  `.playlist_total`, it reshuffles the whole folder.
- It reads the first line, deletes it, and prints the path.
- If the path vanished (file deleted or drive unmounted), it drops that line and
  recurses.

This gives every image one turn before any repeat, without a database.

## Favorites directory resolution

`scripts/wall_fav_lib.sh` implements the offload-drive behavior:

- `WALL_FAV_PRIMARY` defaults to `~/.config/hypr/wall_favorites`.
- `WALL_FAV_FALLBACK` defaults to `~/.config/hypr/wall_favorites_local`.
- If the primary path is a writable directory, use it and merge any fallback
  files into it (never overwriting).
- Otherwise use/create the fallback directory.

The primary path is often a symlink to an external drive. When that drive is
unmounted, the symlink dangles and `[ -d ]` is false, so the fallback is used.

## Favorite toggle

`scripts/fav_wall.sh`:

1. Takes a `flock` on `~/.config/hypr/.fav_wall.lock`.
2. Finds the newest `swaybg` process and reads the argument after `-i` from
   `/proc/<pid>/cmdline`.
3. If the image is already in favorites, removes it (keeping a cache copy if
   the displayed file is the favorite itself).
4. Otherwise copies the displayed image into the active favorites directory.
5. Sends a `notify-send` notification if available.

## Paths

| Path | Purpose |
| --- | --- |
| `~/.config/hypr/wall_favorites/` | Main favorites playlist |
| `~/.config/hypr/wall_favorites_local/` | Fallback when the main path is unavailable |
| `~/.config/hypr/wall_cache/` | Wallhaven downloads and `.playlist` |
| `~/.config/hypr/wall_rotator.log` | Rotation log, capped at 100 lines |
| `~/.config/hypr/.fav_wall.lock` | Favorite-toggle mutex |

## Failure behavior

- No `jq`: API response length is empty, download fails, favorites are used.
- No network: favorites then cache.
- No favorites or cache: logs `Status: ... | Strategy: FAILED | Wallpaper: None`
  and keeps the current background.
- `swaybg` missing: the daemon exits early with a dependency error.
- `pkill swaybg` fails: harmless; a new process is still started.

## Extras

`extras/` contains older hyprpaper-based scripts (`wall_cycle.sh`,
`wallhaven.sh`, `wall_updater.sh`, `workspace_wall.sh`, `workspace_wall.py`).
They are not installed by `install.sh` and are not compatible with `swaybg`
ownership rules if run at the same time as the rotator. They are kept for
reference only.
