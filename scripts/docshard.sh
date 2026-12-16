#!/usr/bin/env bash
# Renders one time range of a khaam-documentary project, without audio, for a sharded documentary.
# The documentary build has no range flag, so this shims `npx` and appends --start/--end
# to the HyperFrames render call, the same trick scripts/shard.sh uses for the stickman kit.
# The audio is dropped here on purpose: the join job muxes the project's own mix.wav over the
# concatenated ranges, so a sharded film sounds exactly like a single-run render.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
: "${SHARD:=0}" "${SHARDS:=4}" "${TOTAL:=646.5}" "${ZIPNAME:=franklin}"
RANGE_START="${START_OVERRIDE:-0}"
RANGE_END="${END_OVERRIDE:-$TOTAL}"
START=$(python3 -c "print(round($RANGE_START+($RANGE_END-$RANGE_START)*$SHARD/$SHARDS,3))")
END=$(python3 -c "print(round($RANGE_START+($RANGE_END-$RANGE_START)*($SHARD+1)/$SHARDS,3))")
echo "range ${START}s .. ${END}s (window ${RANGE_START}..${RANGE_END} of ${TOTAL}s, shard $SHARD of $SHARDS)"

PROJ=/downloads/franklin-khaam
sudo rm -rf "$PROJ"
sudo mkdir -p "$PROJ"
sudo chown -R "$(id -u):$(id -g)" /downloads

PZ=$(ls "$ROOT"/projects/*"$ZIPNAME"*.zip 2>/dev/null | head -1 || true)
if [ -z "$PZ" ]; then
  cat $(ls "$ROOT"/projects/*"$ZIPNAME"*.zip.part* | awk -F".part" '{print $NF"\t"$0}' | sort -n | cut -f2-) > /tmp/project.zip
  PZ=/tmp/project.zip
  echo "reassembled project from parts"
fi
echo "project=$PZ"
unzip -q -o "$PZ" -d "$PROJ"
ls "$PROJ" | head
ls "$PROJ"/صور | wc -l

SZ=$(ls "$ROOT"/vendor/*khaam-documentary*.zip | head -1)
rm -rf /tmp/skill && mkdir -p /tmp/skill
unzip -q -o "$SZ" -d /tmp/skill
cd "$PROJ"
node /tmp/skill/khaam-documentary/scripts/install.mjs --to .
python3 "$ROOT"/scripts/fill-pictures.py "$PROJ"

REAL_NPX=$(command -v npx)
mkdir -p /tmp/shim
cat > /tmp/shim/npx <<EOF
#!/usr/bin/env bash
args=("\$@")
case " \$* " in
  *" render "*) args+=(--start "$START" --end "$END");;
esac
exec "$REAL_NPX" "\${args[@]}"
EOF
chmod +x /tmp/shim/npx
export PATH="/tmp/shim:$PATH"
echo "shimmed npx: $(command -v npx)"

S=$(date +%s)
node .claude/skills/khaam-documentary/scripts/build.mjs documentary.json || echo "build exited non-zero"
E=$(date +%s)
echo "build_seconds=$((E-S))"

mkdir -p "$ROOT/out"
MP4=$(find "$PROJ" -name '*.mp4' -size +100k | head -1 || true)
echo "mp4=$MP4"
if [ -n "$MP4" ]; then
  ffmpeg -hide_banner -loglevel error -y -i "$MP4" -an -c copy "$ROOT/out/part-${SHARD}.mp4"
  ffprobe -v error -show_entries format=duration -of csv=p=0 "$ROOT/out/part-${SHARD}.mp4"
  if [ "$SHARD" = "0" ]; then
    MIX=$(ls "$PROJ"/.khaam-documentary/*/assets/mix.wav 2>/dev/null | head -1 || true)
    echo "mix=$MIX"
    if [ -n "$MIX" ]; then cp "$MIX" "$ROOT/out/mix.wav"; ffprobe -v error -show_entries format=duration -of csv=p=0 "$ROOT/out/mix.wav"; fi
  fi
else
  echo "no segment produced"; exit 1
fi
