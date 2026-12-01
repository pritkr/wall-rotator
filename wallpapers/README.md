# Wallpaper Collection

This folder contains the wallpaper collection bundled with the rotator.

| Folder | Count | Purpose |
| --- | --- | --- |
| `favorites/` | 440 | Main collection played by the rotator |
| `cache/` | 40 | Starter download cache (Wallhaven) |
| `workspaces/` | 7 | `wall1`–`wall6` plus `wallpaper.jpg` for the legacy workspace scripts |
| `lock/` | 1 | `lock_wallpaper.jpg` for Hyprlock |

**Total: 488 files, about 1.9 GB.**

One exact duplicate pair in the source collection was removed:
`painting.jpg` and `wallhaven-zywwky.jpg` had the same SHA-256 hash, so only
`painting.jpg` is kept.

## Sources and attribution

Most files came from [Wallhaven](https://wallhaven.cc). Files named
`wallhaven-<id>.jpg` or `wallhaven-<id>.png` correspond to:

```
https://wallhaven.cc/w/<id>
```

Other filenames (for example `anime-garden-sc.png`, `aesthetic_deer.png`) are
descriptive names kept from the original collection; their original source URLs
are not recorded.

The images remain the property of their original authors. **No license is
granted for the images.** They are included as a personal collection. If you
own an image and want it removed, open an issue in the repository.

## Adding images

- Drop `jpg`, `jpeg`, or `png` files into `~/.config/hypr/wall_favorites/`.
- The `.playlist` state is rebuilt automatically when the file count changes.
- Use `download_wall.sh` to fetch a specific Wallhaven image.
- Do not commit `.playlist`, `.playlist_total`, or logs; they are git-ignored.

## Format notes

- `swaybg` handles JPEG and PNG reliably. The bundled files are left in their
  original formats; no re-encoding was done.
- `swaybg -m fill` crops to fill the output, so aspect ratios other than the
  monitor's are fine but may lose edges.
- For 4K panels, set `WALL_ROTATOR_RESOLUTION=3840x2160` so new downloads are
  not upscaled.
