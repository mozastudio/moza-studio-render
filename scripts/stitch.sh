#!/usr/bin/env bash
# Joins the shard segments, puts the approved voice through the channel voice chain over a quiet
# brown-noise room floor, stamps the logo, and encodes the film. No skill build involved.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/out"
PARTDIR="$(dirname "$(find "$ROOT" -name 'part-*.mp4' | head -1)")"
echo "partdir=$PARTDIR"
cd "$PARTDIR"
find . -name 'part-*.mp4' | sed 's|^\./||' | sort -t- -k2 -n > list.txt
cat list.txt
: > concat.txt
while read -r f; do echo "file '$PWD/$f'" >> concat.txt; done < list.txt
ffmpeg -y -f concat -safe 0 -i concat.txt -c copy "$ROOT/out/joined.mp4"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$ROOT/out/joined.mp4")
echo "joined=$DUR"

# the project, for the approved voice
rm -rf /tmp/reel && mkdir -p /tmp/reel
unzip -q -o "$(ls "$ROOT"/projects/*"${ZIPNAME:-anadfa3-reel}"*.zip | head -1)" -d /tmp/reel
AUDIO=$(find /tmp/reel -name 'narration.*' | head -1)
echo "voice=$AUDIO"
ffprobe -v error -show_entries format=duration -of csv=p=0 "$AUDIO"

LOGO=$(ls "$ROOT"/branding/*logo-white*.png | head -1)
echo "logo=$LOGO"

ffmpeg -y -i "$ROOT/out/joined.mp4" -i "$AUDIO" -i "$LOGO" -filter_complex \
"[1:a]highpass=f=85,lowpass=f=11000,acompressor=threshold=-18dB:ratio=3:attack=8:release=180:makeup=3,aecho=0.9:0.55:18:0.06,alimiter=limit=0.95[voice];\
anoisesrc=color=brown:amplitude=0.0015:d=$DUR[room];\
[voice][room]amix=inputs=2:duration=first:weights=1 0.35[aout];\
[2:v]format=rgba[lg];[0:v][lg]overlay=32:H-h-32[v]" \
  -map "[v]" -map "[aout]" -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -b:a 192k -shortest "$ROOT/out/final.mp4"
ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$ROOT/out/final.mp4"
