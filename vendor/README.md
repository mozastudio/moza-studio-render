# Vendored skills

The four khaam skills are committed here as their original release zips and unpacked by
`scripts/setup-skills.sh` into `.claude/skills/` on every run, so a render job needs no
setup of its own.

| zip | skill | renders |
|---|---|---|
| khaam-motion-2.0.4.zip | khaam-motion | Arabic motion graphics, kinetic type, captions, collage (Python + HyperFrames) |
| khaam-documentary-*.zip | khaam-documentary | 1920x1080 investigation-board documentary from voice + pictures + text |
| khaam-stickman-*.zip | khaam-stickman | 9:16 stickman story Shorts, three.js via HyperFrames |
| khaam-styles-*.zip | khaam-styles | one story in up to three looks (flat cartoon, 2D-in-3D, full 3D) |

All four need Node 22+, ffmpeg/ffprobe and the HyperFrames Chrome that the workflow installs.
