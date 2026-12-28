# Art and animation

## Visual language

A sunny, side-on orchard with a painterly valley, saturated fruit and rounded, friendly machinery. Keep the foreground readable against the detailed backdrop. Use dark warm outlines, bright upper highlights, shaded lower edges and contact shadows. Reserve strong glow for active effects or rewards.

- Match `scenes/Game.tscn` at the 1920 × 1080 design size. `assets/winding_river.png` spans the world. The path shader blends terrain from `orchard_path.png`. Keep boots, tracks, tree bases and furniture grounded on the path.
- Reuse copper, orange enamel, brass fasteners, dark steel bands and warm carved wood. The UI pairs parchment and Georgia-style serif headings with dark brown controls. See `robot_picker_theme.tres`, the wooden menu board and the dark teal assembly blueprint.
- Keep text and hit targets inside curved frames. Check focus, hover, disabled and pressed states, longer labels and enlarged previews. The workshop uses separate frame margins and `workshop_frame.gdshader` to mask outer corners.
- The supplied Dad & Son Game Studio logo is `assets/studio.jpeg`. Preserve the file, aspect ratio and centered presentation on dark navy. The game title comes from the project name.

## Sprite and rig conventions

- Inspect each atlas and its coordinate system before editing. `RivetArtwork.gd` uses game pixels relative to the point between the boots, facing right. `robots/DomeParts.gd` uses the 1536 × 1024 head sheet's source pixels. Retain original proportions, painted contours and joint alignment.
- Animate separate parts around mechanical pivots. GroundArms reuses the original Kettle clips in `assets/robot_motion.tres`. Keep claw closure synchronized with contact. The vacuum mounts at the shoulder. Check both facing directions for gaps, chest overlap, bucket clipping and foot drift.
- Direction changes mirror the rig. Preserve blinks, gaze, nods, waves, naps and burst recoil. Avoid turning the whole head or torso. Gears, fans, lights, steam and antennae still animate independently.
- All seven Rivet heads and the loose head icon use `RivetHead.gd`. Fit `rivet_goggles.svg` with `CLASSIC_FRAME` in game pixels or `DomeParts.GOGGLES` in sheet pixels. Keep the ivory ellipses aligned with the lens coordinates in `robot_dome.gdshader`. Only the pupils and copper lids move inside the rims.
- The workbench skins use `assets/rivet_skins.png`. Each column contains a dome, a boiler and a separate detail for Bee, Racer or Mossy. `RivetSkin.gd` maps the dial centers from sheet pixels and positions the wings, exhaust and ivy behind Rivet's shoulders. Keep the original boots, arm pivots and walk cycle. `RivetHead.gd` animates Bee's antennae and places the goggles and smile above each brim in the orchard, portraits and workbench.
- Reuse retained geometry in `DomeMechanism.gd`. Advance animation time off camera and refresh visible poses on return. The projected wheel uses 336 shared frames. If its shape or lighting changes, run `godot --path . --script tools/BakeClockwork.gd` with a graphics driver and reimport the sheet.
- For wildlife, inspect `FoxRig.gd` and `AnimalAnimationMesh.gd` for layered motion, deformation and contact points. Keep movement consistent with the animal's actual travel.

Inspect the live orchard, crew portrait and workshop at rest and during actions. For performance comparisons, use identical viewport sizes, robot counts and head mixes, including an off-camera pass.
