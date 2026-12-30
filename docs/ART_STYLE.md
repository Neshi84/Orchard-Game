# Art and animation

## Visual language

A sunny, side-on orchard with a painterly valley, saturated fruit and rounded, friendly machinery. Keep the foreground readable against the detailed backdrop. Use dark warm outlines, bright upper highlights, shaded lower edges and contact shadows. Reserve strong glow for active effects or rewards.

- Match `scenes/Game.tscn` at the 1920 × 1080 design size. `assets/winding_river.png` spans the world. The path shader blends terrain from `orchard_path.png`. Keep boots, tracks, wheels, tree bases and furniture grounded on the path.
- Reuse copper, orange enamel, brass fasteners, dark steel bands and warm carved wood. The UI pairs parchment and Georgia-style serif headings with dark brown controls. See `robot_picker_theme.tres`, the wooden menu board and the dark teal assembly blueprint.
- Keep text and hit targets inside curved frames. Check focus, hover, disabled and pressed states, longer labels and enlarged previews. The workshop uses separate frame margins and `workshop_frame.gdshader` to mask outer corners.
- The supplied Dad & Son Game Studio logo is `assets/studio.jpeg`. Preserve the file, aspect ratio and centered presentation on dark navy. The game title comes from the project name.

## Sprite and rig conventions

- The press, piston, brass hubs, slate tread and blue feet share the 1536 x 1024 `assets/bottling_station.png` atlas. The press housing uses an L-shaped polygon to exclude the adjacent rail. Keep the needle pivot and lamp in sheet coordinates. Both cooler variants meet the same inlet. The 600 ms stroke overlaps an 80 ms glass rise with the piston descent, pours for 420 ms and retracts for 100 ms. Shorter test cycles scale all three phases together.
- The conveyor has two 36 px ends and three 32 px middle sections. Adjust `middle_sections` before scene entry to add whole sections. Move the crate and its shadow with the new stop and verify the arm arc. Travel is measured in local game pixels. The shader repeats the inner tread plates and rotates the bolt holes while the polished hub stays lit from above.
- The packing arm uses Rivet's gear, telescoping tube, orange cuffs and `PickingClaw.gd`. Keep the shoulder fixed behind the belt and the upright jaws at the bottle mouth. Check the widest plum, tallest apple and the tank button through the full arc.
- The blue forklift uses the native left-facing body in the 1536 × 1024 `assets/forklift.png` atlas. Both tires rotate by distance. The forks and crate share a pivot. Keep the counter readable as the truck backs east. The truck stays full size on the road and recedes into shadow over the last 210 pixels at the warehouse.
- The 1312 × 1199 `assets/warehouse.png` facade anchors at source point (624, 1170) over the eastern path. The open bay is 260 × 204 game pixels. Slide the slatted shutter behind the lintel and in front of the parked truck. Leave the right eave inside the world edge. The forklift travels in front of planted trees.

- The hopper sits at the left edge of the rack. Keep the expanded platform post clear of the rim. `FruitHopperArtwork.gd` uses the front rail of `assets/fruit_hopper.png` to mask the fruit pile. Keep the Wood sprite and the rail region aligned when resizing. The lamp, fill dial, gate, brass gears and belt move independently. Gear and belt motion stops when the transfer clock is stopped. The lamp flashes blue when a pickup reaches storage. Rivet keeps its usual tool animations and stays in the orchard.

- Inspect each atlas and its coordinate system before editing. `RivetArtwork.gd` uses game pixels relative to the point between the boots, facing right. `robots/DomeParts.gd` uses the 1536 × 1024 head sheet's source pixels. Retain original proportions, painted contours and joint alignment.
- Animate separate parts around mechanical pivots. GroundArms reuses the original Kettle clips in `assets/robot_motion.tres`. Keep claw closure synchronized with contact. The vacuum mounts at the shoulder. Check both facing directions for gaps, chest overlap, bucket clipping and foot drift.
- Direction changes mirror the rig. Preserve blinks, gaze, nods, waves, naps and burst recoil. Avoid turning the whole head or torso. Gears, fans, lights, steam and antennae still animate independently.
- `RivetWheels.gd` projects the rotating face of `assets/rivet_wheels.png` and draws the tread between the two rims. The far tire sits behind the boiler and the near one in front, under the basket. Keep the 1086 × 1448 sheet and its separate fender region aligned with `robot_enamel.gdshader`. Only the guard takes the paint tint.
- All seven Rivet heads and the loose head icon use `RivetHead.gd`. Fit `rivet_goggles.svg` with `CLASSIC_FRAME` in game pixels or `DomeParts.GOGGLES` in sheet pixels. Keep the ivory ellipses aligned with the lens coordinates in `robot_dome.gdshader`. Only the pupils and copper lids move inside the rims.
- The workbench skins use `assets/rivet_skins.png`. Each column contains a dome, a boiler and a separate detail for Bee, Racer or Mossy. `RivetSkin.gd` maps the dial centers from sheet pixels and positions the wings, exhaust and ivy behind Rivet's shoulders. Racer always rolls on wheels with red fenders. Mossy and grounded Bee keep the original boots and walk cycle. All three share Rivet's arm pivots. `RivetHead.gd` animates Bee's antennae and places the goggles and smile above each brim in the orchard, portraits and workbench.
- During flight, Bee spreads its wings, beats the smaller wing slightly behind the larger one and tucks both boots. The whole rig rises about 78 game pixels. Keep the shadow on the path as it shrinks and fades. The workbench preview stays grounded.
- Reuse retained geometry in `DomeMechanism.gd`. Advance animation time off camera and refresh visible poses on return. The projected wheel uses 336 shared frames. If its shape or lighting changes, run `godot --path . --script tools/BakeClockwork.gd` with a graphics driver and reimport the sheet.
- For wildlife, inspect `FoxRig.gd` and `AnimalAnimationMesh.gd` for layered motion, deformation and contact points. Keep movement consistent with the animal's actual travel.

Inspect the live orchard, crew portrait and workshop at rest and during actions. For performance comparisons, use identical viewport sizes, robot counts and head mixes, including an off-camera pass.
