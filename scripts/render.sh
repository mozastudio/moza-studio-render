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
    ( cd "$PROJECT" && node "$ROOT/.claude/skills/khaam-styles/scripts/listen.mjs "$VOICE" --film "$FILM" )
    ;;
  motion)
    python3 "$ROOT/.claude/skills/khaam-motion/scripts/preflight.py"
    if [ -n "$PLAN" ]; then ( cd "$PROJECT" && bash "$PLAN" ); fi
    ;;
  *)
    echo "unknown skill: $SKILL"; exit 1
    ;;
esac
