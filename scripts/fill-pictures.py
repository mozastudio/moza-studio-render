#!/usr/bin/env python3
"""Give the documentary build the picture file names its plan expects.

The approved documentary.json points at pictures by absolute path, and most of them
end in .png while the bundle ships the same pictures as .jpg. This copies each
picture to the name the plan asks for, without touching documentary.json.
"""
import json
import os
import re
import shutil
import sys

root = sys.argv[1] if len(sys.argv) > 1 else "/downloads/franklin-khaam"
plan = os.path.join(root, "documentary.json")
with open(plan, encoding="utf-8") as f:
    data = json.load(f)
text = json.dumps(data, ensure_ascii=False)

refs = set()
for path in re.findall(r"/(?:[^\s\"'\\]+/)+[^\s\"'\\]+", text):
    if os.path.splitext(path)[1].lower() in (".png", ".jpg", ".jpeg", ".webp"):
        refs.add(path)

made = 0
missing = []
for ref in sorted(refs):
    if os.path.exists(ref):
        continue
    base = os.path.splitext(os.path.basename(ref))[0]
    folder = os.path.dirname(ref)
    for ext in (".jpg", ".jpeg", ".png", ".webp"):
        candidate = os.path.join(folder, base + ext)
        if os.path.exists(candidate):
            shutil.copyfile(candidate, ref)
            made += 1
            break
    else:
        missing.append(ref)

print("references:", len(refs), "filled:", made, "still missing:", len(missing))
for m in missing:
    print("  missing:", m)
