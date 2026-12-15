#!/usr/bin/env bash
# Joins the shard segments, puts the original voice back at 0, stamps the logo bottom-left.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/out"
cd "$ROOT/parts"
ls -1 part-*.mp4 | sort -t- -k2 -n > list.txt
cat list.txt
: > concat.txt
while read -r f; do echo "file '$PWD/$f'" >> concat.txt; done < list.txt
ffmpeg -y -f concat -safe 0 -i concat.txt -c copy "$ROOT/out/joined.mp4"

rm -rf /tmp/reel && mkdir -p /tmp/reel
unzip -q -o "$(ls "$ROOT"/projects/*stickman-reel.zip | head -1)" -d /tmp/reel
AUDIO=$(find /tmp/reel -name 'narration.wav' | head -1)
LOGO=$(ls "$ROOT"/branding/*logo-white*.png | head -1)

ffmpeg -y -i "$ROOT/out/joined.mp4" -i "$AUDIO" -i "$LOGO" \
  -filter_complex "[2:v]format=rgba[lg];[0:v][lg]overlay=32:H-h-32[v]" \
  -map "[v]" -map 1:a -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -b:a 192k -shortest "$ROOT/out/final.mp4"
ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$ROOT/out/final.mp4"
