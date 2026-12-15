#!/usr/bin/env bash
# Unpacks every vendored khaam skill zip in vendor/ into .claude/skills/.
set -euo pipefail
mkdir -p .claude/skills
for z in vendor/*.zip; do
  [ -e "$z" ] || continue
  echo "unpacking $z"
  unzip -q -o "$z" -d .claude/skills/
done
ls -1 .claude/skills
