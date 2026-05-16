#!/bin/bash
# dracula-accent.sh
# Reads a video (mp4, mkv, avi, mov, webm) or image (png, jpg, jpeg, webp,
# bmp, gif, tiff) and returns the best matching Dracula theme based on the
# file's accent color.
#
# Usage:  ./dracula-accent.sh <file>
#
# Dependencies: python3, ffmpeg (videos only)
#   The script manages its own venv and installs Pillow automatically.

set -euo pipefail

# ── Argument check ─────────────────────────────────────────────────────────────
if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <file>"
    echo "       Supported: mp4 mkv avi mov webm  |  png jpg jpeg webp bmp gif tiff"
    exit 1
fi

INPUT="$1"

if [[ ! -f "$INPUT" ]]; then
    echo "Error: file not found — $INPUT"
    exit 1
fi

# ── Detect file type ───────────────────────────────────────────────────────────
EXT="${INPUT##*.}"
EXT="${EXT,,}"   # lowercase

case "$EXT" in
    mp4|mkv|avi|mov|webm)
        FILE_TYPE="video"
        ;;
    png|jpg|jpeg|webp|bmp|gif|tiff|tif)
        FILE_TYPE="image"
        ;;
    *)
        echo "Error: unsupported file format — .${EXT}"
        echo "       Videos : mp4 mkv avi mov webm"
        echo "       Images : png jpg jpeg webp bmp gif tiff"
        exit 1
        ;;
esac

# ── Dependency checks ──────────────────────────────────────────────────────────
if ! command -v python3 &>/dev/null; then
    echo "Error: python3 is required."
    exit 1
fi

if [[ "$FILE_TYPE" == "video" ]] && ! command -v ffmpeg &>/dev/null; then
    echo "Error: ffmpeg is required for video files."
    echo "       Ubuntu/Debian: sudo apt install ffmpeg"
    echo "       Arch:          sudo pacman -S ffmpeg"
    exit 1
fi

# ── Venv setup (created once, reused on subsequent runs) ──────────────────────
VENV_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/dracula-accent/venv"

if [[ ! -f "$VENV_DIR/bin/activate" ]]; then
    echo "Setting up Python venv..."
    python3 -m venv "$VENV_DIR"
    "$VENV_DIR/bin/pip" install --quiet pillow
    echo "Done."
fi

source "$VENV_DIR/bin/activate"

# ── Extract first frame (videos only) ─────────────────────────────────────────
if [[ "$FILE_TYPE" == "video" ]]; then
    TARGET=$(mktemp /tmp/dracula_frame_XXXXXX.png)
    trap "rm -f '$TARGET'" EXIT
    ffmpeg -loglevel error -i "$INPUT" -vframes 1 -q:v 2 "$TARGET"
else
    TARGET="$INPUT"
fi

# ── Color analysis ─────────────────────────────────────────────────────────────
python3 - "$TARGET" << 'PYTHON'
import sys
import colorsys
from PIL import Image


# ── Dracula accent palette ─────────────────────────────────────────────────────
DRACULA = {
    "blue":    "#6272a4",
    "red":     "#ff5555",
    "orange":  "#ffb86c",
    "yellow":  "#f1fa8c",
    "green":   "#50fa7b",
    "cyan":    "#8be9fd",
    "purple":  "#bd93f9",
    "pink":    "#ff79c6",
}

ANSI = {
    "blue":    "\033[38;2;98;114;164m",
    "red":     "\033[38;2;255;85;85m",
    "orange":  "\033[38;2;255;184;108m",
    "yellow":  "\033[38;2;241;250;140m",
    "green":   "\033[38;2;80;250;123m",
    "cyan":    "\033[38;2;139;233;253m",
    "purple":  "\033[38;2;189;147;249m",
    "pink":    "\033[38;2;255;121;198m",
}
RESET = "\033[0m"
BOLD  = "\033[1m"


def hex_to_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))


def rgb_to_lab(rgb):
    """Convert sRGB (0-255 each) to CIE L*a*b* for perceptual color distance."""
    r, g, b = [x / 255.0 for x in rgb]

    def linearize(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = linearize(r), linearize(g), linearize(b)

    x = r * 0.4124564 + g * 0.3575761 + b * 0.1804375
    y = r * 0.2126729 + g * 0.7151522 + b * 0.0721750
    z = r * 0.0193339 + g * 0.1191920 + b * 0.9503041

    x, y, z = x / 0.95047, y / 1.00000, z / 1.08883

    def f(t):
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116

    L = 116 * f(y) - 16
    a = 500 * (f(x) - f(y))
    b = 200 * (f(y) - f(z))
    return L, a, b


def delta_e(c1, c2):
    """Perceptual color distance (CIE76) between two sRGB colors."""
    l1, a1, b1 = rgb_to_lab(c1)
    l2, a2, b2 = rgb_to_lab(c2)
    return ((l1 - l2) ** 2 + (a1 - a2) ** 2 + (b1 - b2) ** 2) ** 0.5


# ── Load and sample frame ──────────────────────────────────────────────────────
img = Image.open(sys.argv[1]).convert("RGB").resize((200, 200))
colors = img.getcolors(maxcolors=200 * 200)

# ── Score pixels by saturation (accent = vibrant, not gray/dark/white) ─────────
scored = []
for count, (r, g, b) in colors:
    _, lightness, saturation = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    if saturation > 0.25 and 0.15 < lightness < 0.90:
        scored.append((count * saturation ** 2, (r, g, b)))

if not scored:
    scored = [(count, rgb) for count, rgb in colors]

scored.sort(reverse=True)
accent_rgb = scored[0][1]
accent_hex = "#{:02x}{:02x}{:02x}".format(*accent_rgb)

# ── Match to nearest Dracula color (perceptual distance) ──────────────────────
best_name, best_dist = None, float("inf")
for name, hex_color in DRACULA.items():
    d = delta_e(accent_rgb, hex_to_rgb(hex_color))
    if d < best_dist:
        best_dist, best_name = d, name

# ── Output ────────────────────────────────────────────────────────────────────
accent_ansi = "\033[38;2;{};{};{}m".format(*accent_rgb)
matched_ansi = ANSI[best_name]
matched_hex  = DRACULA[best_name]

print()
print(f"  {BOLD}Accent color detected{RESET}   {accent_ansi}██████{RESET}  {accent_hex}")
print(f"  {BOLD}Closest Dracula color{RESET}   {matched_ansi}██████{RESET}  {matched_hex}  ({best_name})")
print()
PYTHON
