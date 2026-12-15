#!/usr/bin/env bash
# Measures one shard-sized render: machine facts, prep cost, frames cost at a given worker count.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
W="${WORKERS:-2}"
RANGE="${RANGE:-10}"
ZIPNAME="${ZIPNAME:-talabur}"

echo "== machine =="
nproc
lscpu | grep -E 'Model name|^CPU\(s\)|Thread|Core|MHz' | head -6
free -m | head -2
df -h / | tail -1

rm -rf /tmp/reel && mkdir -p /tmp/reel
ZIPFILE=$(ls "$ROOT"/projects/*"$ZIPNAME"*.zip 2>/dev/null | head -1 || true)
if [ -z "$ZIPFILE" ]; then
  PARTS=$(ls "$ROOT"/projects/*"$ZIPNAME"*.zip.part* 2>/dev/null | sort || true)
  cat $PARTS > /tmp/project.zip
  ZIPFILE=/tmp/project.zip
  echo "reassembled from $(echo "$PARTS" | wc -l) parts"
fi
unzip -q -o "$ZIPFILE" -d /tmp/reel
cd /tmp/reel
PLAN=$(find . -name plan.json | head -1)
WORDS=$(find . -name words.json | head -1)
AUDIO=$(find . -name 'narration.*' | head -1)
SKILLDIR="$PWD/.claude/skills/khaam-stickman"
echo "skill=$SKILLDIR"

REAL_NPX=$(command -v npx)
mkdir -p /tmp/shim
cat > /tmp/shim/npx <<EOF
#!/usr/bin/env bash
args=()
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--workers" ]; then args+=("$W"); else args+=("\$a"); fi
  prev="\$a"
done
case " \$* " in
  *" render "*"video.mp4"*) args+=(--start 0 --end $RANGE);;
esac
exec "$REAL_NPX" "\${args[@]}"
EOF
chmod +x /tmp/shim/npx
export PATH="/tmp/shim:$PATH"

echo "== hyperframes render flags =="
"$REAL_NPX" --yes hyperframes@0.8.225 render --help 2>&1 | head -40 || true

prep() {
  local r="$1"
  local t0=$(date +%s)
  RANGEOVER="$r" bash -c "true"
  node "$SKILLDIR/scripts/build.mjs" film "$PLAN" --words "$WORDS" --audio "$AUDIO" >/tmp/build_$2.log 2>&1 || true
  local t1=$(date +%s)
  echo $((t1-t0))
}

echo "== prep run (0.5 s range, build + encode overhead) =="
mkdir -p /tmp/shim2
cat > /tmp/shim2/npx <<EOF
#!/usr/bin/env bash
args=()
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--workers" ]; then args+=("$W"); else args+=("\$a"); fi
  prev="\$a"
done
case " \$* " in
  *" render "*"video.mp4"*) args+=(--start 0 --end 0.5);;
esac
exec "$REAL_NPX" "\${args[@]}"
EOF
chmod +x /tmp/shim2/npx
T0=$(date +%s)
PATH="/tmp/shim2:$PATH" node "$SKILLDIR/scripts/build.mjs" film "$PLAN" --words "$WORDS" --audio "$AUDIO" >/tmp/build_prep.log 2>&1 || true
T1=$(date +%s)
PREP=$((T1-T0))
echo "prep_seconds=$PREP"

echo "== render run (${RANGE} s range, workers=$W) =="
T2=$(date +%s)
node "$SKILLDIR/scripts/build.mjs" film "$PLAN" --words "$WORDS" --audio "$AUDIO" >/tmp/build_render.log 2>&1 || true
T3=$(date +%s)
REND=$((T3-T2))
FRAMES=$(python3 -c "print(int(float('$RANGE')*30))")
echo "render_seconds=$REND frames=$FRAMES sec_per_frame=$(python3 -c "print(round($REND/$FRAMES,2))")"
echo "stage_split: prep=${PREP}s frames=$((REND-PREP))s of total=${REND}s"
tail -5 /tmp/build_render.log || true

{
  echo "### bench workers=$W range=${RANGE}s"
  echo "- cores: $(nproc)"
  echo "- prep (0.5 s): ${PREP}s"
  echo "- full (${RANGE} s, ${FRAMES} frames): ${REND}s"
  echo "- frames only: $((REND-PREP))s => $(python3 -c "print(round(($REND-$PREP)/$FRAMES,2))") s/frame"
} >> "$GITHUB_STEP_SUMMARY"
