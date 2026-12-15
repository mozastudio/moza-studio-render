#!/usr/bin/env bash
# Joins the shard segments, runs the skill's own sound design over the whole film, stamps the logo.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/out"
cd "$ROOT/parts"
ls -1 part-*.mp4 | sort -t- -k2 -n > list.txt
cat list.txt
: > concat.txt
while read -r f; do echo "file '$PWD/$f'" >> concat.txt; done < list.txt
ffmpeg -y -f concat -safe 0 -i concat.txt -c copy "$ROOT/out/joined.mp4"
ffprobe -v error -show_entries format=duration -of csv=p=0 "$ROOT/out/joined.mp4"

# the project, for the plan, the voice and the skill's own sound design
rm -rf /tmp/reel && mkdir -p /tmp/reel
unzip -q -o "$(ls "$ROOT"/projects/*"${ZIPNAME:-anadfa3-reel}"*.zip | head -1)" -d /tmp/reel
cd /tmp/reel
PLAN=$(find . -name plan.json | head -1)
WORDS=$(find . -name words.json | head -1)
AUDIO=$(find . -name 'narration.*' | head -1)

# run the build with a half-second render range: it still writes the full-length mix (sfx + bed + voice at -14 LUFS)
REAL_NPX=$(command -v npx)
mkdir -p /tmp/shim
cat > /tmp/shim/npx <<EOF
#!/usr/bin/env bash
args=("\$@")
case " \$* " in
  *" render "*"video.mp4"*) args+=(--start 0 --end 0.5);;
esac
exec "$REAL_NPX" "\${args[@]}"
EOF
chmod +x /tmp/shim/npx
export PATH="/tmp/shim:$PATH"
SKILLDIR="$PWD/.claude/skills/khaam-stickman"
[ -d "$SKILLDIR" ] || SKILLDIR="$ROOT/.claude/skills/khaam-stickman"
echo "skill=$SKILLDIR"
node "$SKILLDIR/scripts/build.mjs" film "$PLAN" --words "$WORDS" --audio "$AUDIO" || echo "build exited non-zero, continuing if the mix exists"

MIX=$(find . -path '*.stickman*' -name 'final.wav' | head -1)
echo "mix=$MIX"
[ -n "$MIX" ] || { echo "no sound mix produced by the skill"; exit 1; }
ffprobe -v error -show_entries format=duration -of csv=p=0 "$MIX"

LOGO=$(ls "$ROOT"/branding/*logo-white*.png | head -1)
ffmpeg -y -i "$ROOT/out/joined.mp4" -i "$MIX" -i "$LOGO" \
  -filter_complex "[2:v]format=rgba[lg];[0:v][lg]overlay=32:H-h-32[v]" \
  -map "[v]" -map 1:a -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -b:a 192k -shortest "$ROOT/out/final.mp4"
ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$ROOT/out/final.mp4"
