# dracula-accent

Reads an image or the first frame of a video and returns the closest color from the [Dracula](https://draculatheme.com) palette, so you can match your themes to your wallpaper.

## Usage

```bash
./dracula-accent.sh <file>
```

**Example output:**

```
  Accent color detected   ██████  #7b68ee
  Closest Dracula color   ██████  #bd93f9  (purple)
```

## Supported formats

| Type   | Extensions                        |
|--------|-----------------------------------|
| Video  | `mp4` `mkv` `avi` `mov` `webm`   |
| Image  | `png` `jpg` `jpeg` `webp` `bmp` `gif` `tiff` |

## Dependencies

- **python3**
- **ffmpeg** — only required for video files
  ```bash
  # Ubuntu/Debian
  sudo apt install ffmpeg

  # Arch
  sudo pacman -S ffmpeg
  ```
  To install FFmpeg on Fedora, follow the official RPM Fusion guides:
  - https://rpmfusion.org/Configuration
  - https://rpmfusion.org/Howto/Multimedia


Pillow is installed automatically into an isolated venv on the first run:

```
~/.local/share/dracula-accent/venv/
```

## How it works

1. **Frame extraction** — for videos, ffmpeg pulls the first frame as a PNG; images are used directly.
2. **Color sampling** — the frame is resized to 200×200 and every pixel is scored by `count × saturation²`, heavily favouring vivid colors over dark backgrounds, grays, and near-whites.
3. **Palette matching** — the dominant accent color is compared against the 8 Dracula accent colors using [CIE L\*a\*b\*](https://en.wikipedia.org/wiki/CIELAB_color_space) perceptual distance (ΔE), which is more accurate than plain RGB distance for human color perception.

## Dracula accent colors

| Name      | Hex       |
|-----------|-----------|
| `blue`    | `#6272a4` |
| `red`     | `#ff5555` |
| `orange`  | `#ffb86c` |
| `yellow`  | `#f1fa8c` |
| `green`   | `#50fa7b` |
| `cyan`    | `#8be9fd` |
| `purple`  | `#bd93f9` |
| `pink`    | `#ff79c6` |
