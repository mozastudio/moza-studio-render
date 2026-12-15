#!/usr/bin/env bash
# Renders one film. Usage: scripts/render.sh <skill> <project-dir> [<plan-file>]
#   test         the built-in 10s pipeline test (project/index.html)
#   documentary  node .claude/skills/khaam-documentary/scripts/build.mjs "<project>/documentary.json"
#   stickman     node .claude/skills/khaam-stickman/scripts/build.mjs film "<plan>" [--audio <voice>]  (run in project dir)
#   styles       node .claude/skills/khaam-styles/scripts/build.mjs film "<plan>"  (run in project dir)
#   motion       python .claude/skills/khaam-motion/scripts/preflight.py, then the project's own build route
set -euo pipefail
SKILL="${1:-test}"
PROJECT="${2:-}"
PLAN="${3:-}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

case "$SKILL" in
  test)
    node "$ROOT/render.mjs"
    ;;
  documentary)
    node "$ROOT/.claude/skills/khaam-documentary/scripts/build.mjs" "$PROJECT/documentary.json"
    ;;
  stickman)
    [ -n "$PLAN" ] || { echo "stickman needs a plan file (input: plan)"; exit 1; }
    ( cd "$PROJECT" && node "$ROOT/.claude/skills/khaam-stickman/scripts/build.mjs" film "$PLAN" ${VOICE:+--audio "$VOICE"} )
    ;;
  styles)
    [ -n "$PLAN" ] || { echo "styles needs a plan file (input: plan)"; exit 1; }
    ( cd "$PROJECT" && node "$ROOT/.claude/skills/khaam-styles/scripts/build.mjs" film "$PLAN" ${LOOKS:+--looks "$LOOKS"} )
    ;;
  styles-align)
    [ -n "$PLAN" ] || { echo "styles-align needs the plan file (input: plan)"; exit 1; }
    ( cd "$PROJECT" && node "$ROOT/.claude/skills/khaam-styles/scripts/listen.mjs" "$VOICE" --film "$FILM" )
    ;;
  stickman-reel)
    # the finished handover project, zipped at projects/stickman-reel.zip: render it and stamp the logo
    rm -rf /tmp/reel && mkdir -p /tmp/reel
    ZIP=$(ls "$ROOT"/projects/*stickman-reel.zip | head -1)
    unzip -q -o "$ZIP" -d /tmp/reel
    cd /tmp/reel
    PLAN=$(find . -name plan.json | head -1)
    WORDS=$(find . -name words.json | head -1)
    AUDIO=$(find . -name 'narration.wav' | head -1)
    echo "plan=$PLAN words=$WORDS audio=$AUDIO"
    node "$ROOT/.claude/skills/khaam-stickman/scripts/build.mjs" film "$PLAN" --words "$WORDS" --audio "$AUDIO"
    MP4=$(find . -name '*.mp4' | head -1)
    [ -n "$MP4" ] || { echo "no mp4 produced"; exit 1; }
    LOGO=$(ls "$ROOT"/branding/*logo-white*.png 2>/dev/null | head -1)
    mkdir -p "$ROOT/out"
    if [ -n "$LOGO" ]; then
      ffmpeg -y -i "$MP4" -i "$LOGO" -filter_complex "[1:v]format=rgba[lg];[0:v][lg]overlay=32:H-h-32" -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a copy "$ROOT/out/final.mp4"
    else
      cp "$MP4" "$ROOT/out/final.mp4"
    fi
    ;;
  motion)
    python3 "$ROOT/.claude/skills/khaam-motion/scripts/preflight.py"
    if [ -n "$PLAN" ]; then ( cd "$PROJECT" && bash "$PLAN" ); fi
    ;;
  *)
    echo "unknown skill: $SKILL"; exit 1
    ;;
esac
