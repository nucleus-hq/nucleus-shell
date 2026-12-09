#!/usr/bin/env bash
# Pick a wallpaper for a monitor.
#
#   changebg.sh <monitor> [<monitor> ...]
#
# With one monitor it goes straight to the file chooser; with several it asks which one first.
# Prints "<monitor>|<absolute file path>", or "null" if the user cancelled / nothing could be done.

START_DIR="$HOME/Pictures/Wallpapers"
[ -d "$START_DIR" ] || START_DIR="$HOME"

if ! command -v zenity >/dev/null 2>&1; then
    notify-send "Nucleus Shell" "zenity is required to pick a wallpaper" 2>/dev/null
    echo "null"
    exit 0
fi

MONITORS=("$@")
if [ "${#MONITORS[@]}" -eq 0 ]; then
    echo "null"
    exit 0
fi

# NOTE: never call this variable DISPLAY, that is the X11 env var zenity itself needs.
if [ "${#MONITORS[@]}" -eq 1 ]; then
    TARGET="${MONITORS[0]}"
else
    TARGET=$(zenity --list \
        --title="Select Display" \
        --column="Monitor" \
        "${MONITORS[@]}" \
        --height=300 \
        --width=300 2>/dev/null)
fi

[ -z "$TARGET" ] && echo "null" && exit 0

FILE=$(zenity --file-selection \
    --title="Select Wallpaper for $TARGET" \
    --filename="$START_DIR/" \
    --file-filter="Images | *.png *.jpg *.jpeg *.webp *.bmp *.svg *.gif" \
    2>/dev/null)

[ -z "$FILE" ] && echo "null" && exit 0

# Output format: monitor|path   (the shell turns the path into a proper file:// url)
echo "$TARGET|$FILE"
