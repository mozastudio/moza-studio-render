#!/usr/bin/env bash
# Renders one shard of the stickman reel: build the project, render only this second-range, keep the segment.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
: "${SHARD:=0}" "${SHARDS:=4}" "${TOTAL:=74.621}" "${WORKERS:=4}"
START=$(python3 -c "print(round($TOTAL*$SHARD/$SHARDS,3))")
END=$(python3 -c "print(round($TOTAL*($SHARD+1)/$SHARDS,3))")
echo "shard $SHARD of $SHARDS: ${START}s .. ${END}s of ${TOTAL}s"

rm -rf /tmp/reel && mkdir -p /tmp/reel
ZIPFILE=$(ls "$ROOT"/projects/*"${ZIPNAME:-anadfa3-reel}"*.zip 2>/dev/null | head -1 || true)
if [ -z "$ZIPFILE" ]; then
  PARTS=$(ls "$ROOT"/projects/*"${ZIPNAME:-anadfa3-reel}"*.zip.part* 2>/dev/null | awk -F".part" '{print $NF"\t"$0}' | sort -n | cut -f2- || true)
  if [ -n "$PARTS" ]; then
    cat $PARTS > /tmp/project.zip
    ZIPFILE=/tmp/project.zip
    echo "reassembled project zip from $(echo "$PARTS" | wc -l) parts"
    md5sum /tmp/project.zip
  fi
fi
echo "zipfile=$ZIPFILE"
unzip -q -o "$ZIPFILE" -d /tmp/reel
cd /tmp/reel
PLAN=$(find . -name plan.json | head -1)
WORDS=$(find . -name words.json | head -1)
AUDIO=$(find . -name 'narration.*' | head -1)

# a shim so the build's own render call carries the shard's range
REAL_NPX=$(command -v npx)
mkdir -p /tmp/shim
cat > /tmp/shim/npx <<EOF
#!/usr/bin/env bash
args=()
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--workers" ]; then args+=("$WORKERS"); else args+=("\$a"); fi
  prev="\$a"
done
case " \$* " in
  *" render "*"video.mp4"*) args+=(--start "$START" --end "$END");;
esac
exec "$REAL_NPX" "\${args[@]}"
EOF
chmod +x /tmp/shim/npx
export PATH="/tmp/shim:$PATH"

set +e
SKILLDIR="$ROOT/.claude/skills/khaam-stickman"
[ -d "$(dirname "$PLAN")/../.claude/skills/khaam-stickman" ] && SKILLDIR="$(cd "$(dirname "$PLAN")/.." && pwd)/.claude/skills/khaam-stickman"
[ -d ".claude/skills/khaam-stickman" ] && SKILLDIR="$PWD/.claude/skills/khaam-stickman"
echo "skill=$SKILLDIR"
node "$SKILLDIR/scripts/build.mjs" film "$PLAN" --words "$WORDS" --audio "$AUDIO"
RC=$?
set -e
echo "build exit=$RC"

mkdir -p "$ROOT/out"
MP4=$(find . -name '*.mp4' -size +100k | head -1 || true)
if [ -n "$MP4" ]; then
  cp "$MP4" "$ROOT/out/part-$SHARD.mp4"
  ffprobe -v error -show_entries format=duration -of csv=p=0 "$ROOT/out/part-$SHARD.mp4" || true
else
  echo "no segment produced"; exit 1
fi
