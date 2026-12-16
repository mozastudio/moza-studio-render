#!/usr/bin/env bash
# Renders one time range of a khaam-documentary project.
# The documentary build has no range flag, so this shims `npx` and appends --start/--end
# to the HyperFrames render call, the same trick scripts/shard.sh uses for the stickman kit.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
: "${SHARD:=0}" "${SHARDS:=4}" "${TOTAL:=646.5}"
START="${START_OVERRIDE:-$(python3 -c "print(round($TOTAL*$SHARD/$SHARDS,3))")}"
END="${END_OVERRIDE:-$(python3 -c "print(round($TOTAL*($SHARD+1)/$SHARDS,3))")}"
echo "range ${START}s .. ${END}s of ${TOTAL}s"

PROJ=/downloads/franklin-khaam
sudo rm -rf "$PROJ"
sudo mkdir -p "$PROJ"
sudo chown -R "$(id -u):$(id -g)" /downloads

PZ=$(ls "$ROOT"/projects/*franklin*.zip 2>/dev/null | head -1 || true)
if [ -z "$PZ" ]; then
  cat $(ls "$ROOT"/projects/*franklin*.zip.part* | awk -F".part" '{print $NF"\t"$0}' | sort -n | cut -f2-) > /tmp/franklin.zip
  PZ=/tmp/franklin.zip
  echo "reassembled project from parts"
fi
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
  cp "$MP4" "$ROOT/out/part-${SHARD}.mp4"
  ffprobe -v error -show_entries format=duration -of csv=p=0 "$ROOT/out/part-${SHARD}.mp4"
else
  echo "no segment produced"; exit 1
fi
