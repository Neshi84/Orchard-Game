---
name: orchard-assets
description: Audit or prepare Orchard sprite sheets, alpha, atlas regions, baked assets and Godot import metadata. Use for source file processing and import issues.
---

# Process an asset

1. Locate consumers with `git grep -n -F 'filename.png' -- scenes scripts assets tools`. Follow indirect paths and inspect source dimensions, regions, pivots, filtering and mipmaps. Check [art conventions](../../../docs/ART_STYLE.md) before changing a sheet.
2. Run `python tools/assets.py` before and after. For uniform grids, use `--grid <png> <columns> <rows>` to print frame rectangles. Irregular pieces use explicit regions in the rig. Preserve transparent margins and alignment when preparing replacements.
3. Stage candidate files outside the import tree and inspect them at game scale. For wheel geometry or lighting edits use the existing graphics-only `tools/BakeClockwork.gd` recipe in the art guide. It overwrites the shared sheet.
4. Reimport after a source change. Check the generated sidecar diff, visible seams, motion endpoints and edge pixels over light and dark backgrounds. Header checks alone cannot verify pixel content.
