# Experimental modular robot V2

Rivet remains the only buildable robot. The [workbench skins](GAME_DESIGN.md#rivet-and-the-workshop) use Rivet's original rig and their own [painted atlas](../assets/rivet_skins.png). The V2 artwork, interchangeable drives and separate arm animations remain experimental.

## Try the playground first

Open [RobotPlayground.tscn](../scenes/dev/RobotPlayground.tscn) in Godot 4.7 and press **F6**. The playground never opens a workshop save. The apples are display sprites, and the comparison uses Rivet's detached idle artwork. Neither robot can claim a job.

| Control | Effect |
| --- | --- |
| Style | Brass (default), Bee, Racer or Mossy |
| Drive | Wheel (default), Legs or Tracks |
| 1 through 5 | Idle, Move, Harvest, Carry, Unload |
| Space, R | Pause or play, restart the current clip |
| Timeline | Drag to pause and examine a pose |
| Speed | Play V2 at 0.25× to 2× |
| Zoom | Scale from 0.5× to 4×. Comparison caps both robots at 2.75× so they fit. |
| Wicker basket, Antenna | Toggle the two cosmetic modules |
| Face left, Compare with Rivet, Plain background | Mirror both rigs, bring in Rivet, or inspect edges against dark teal |

Choose **Move** to watch the gait or tread links. Change either row while paused to compare all 12 combinations at the same instant. Bee adds striped enamel, two moving wings and paired feelers. Racer has a red shell, cream racing stripes and an exhaust pipe. Mossy has green lenses, flowers and trailing ivy. The antenna switch controls both feelers on Bee. No hats are fitted.

To inspect contact, choose Harvest and scrub to 1.09 seconds. Watch the gripper withdraw, open over the basket and let the apple settle behind the rim. Carry and Unload demonstrate possible future interactions. They do not add a delivery trip or change inventory.

## Try the first helper in the orchard

With [GODOT_BIN configured](DEVELOPMENT.md#local-commands), run one of these commands from the project root in PowerShell.

```powershell
# Isolated preview, equivalent to F6
& $env:GODOT_BIN --path . res://scenes/dev/RobotPlayground.tscn

# Normal menu and game, with V2 requested for Rivet 1
& $env:GODOT_BIN --path . -- --robot-v2

# Example with a specific combination
& $env:GODOT_BIN --path . -- --robot-v2 --robot-v2-style=bee --robot-v2-drive=legs
```

The last two commands start the regular game with its usual save and autosave behavior. The preview requires a debug build and the explicit `--robot-v2` flag. Choose `brass`, `bee`, `racer` or `mossy` for the style and `wheel`, `legs` or `tracks` for the drive. Unknown options are ignored. The choices apply only for this run. The adapter previews Rivet 1 only while its workbench skin is Original. A saved Bee, Racer or Mossy skin takes precedence. The crew portrait and workbench always show the saved skin.

| Equipped on Rivet 1 | Live appearance with the flag |
| --- | --- |
| Classic head, ground claws or picking claw, optional bucket | V2 with the selected style and drive. Only Brass uses the current paint tint. |
| Tracks with otherwise supported gear | V2 displays tracks until the fitted tracks are removed. The requested preview drive then returns. |
| Fitted Wheels, vacuum, shaker, twin or experimental engine, or a different head | Original Rivet with the fitted gear. Removing unsupported items restores V2. |

Preview drives have no effect on speed or abilities. Only actual equipment changes gameplay. The live basket follows Rivet's off-hand catch point. The playground puts it in front to match the concept art. A tool change during a reach or carry follows the original pending mount rules.

## Rig and timing

- [RobotV2Visual](../scenes/robots/v2/RobotV2Visual.tscn) faces right with the ground contact at the origin. It uses 21 transparent PNGs in `assets/robots/v2/`. The eye and finger sprites are reused. The front rim shares the basket texture. Keep mipmaps on when replacing parts.
- [RobotV2Shell](../scripts/robots/v2/RobotV2Shell.gd) registers each dome by its near eye socket. The chassis carries the head, both arm roots, cargo and style details. The head carries the lenses and both antenna mounts.
- [RobotV2Drive](../scripts/robots/v2/RobotV2Drive.gd) holds the wheel axle at (0, -21). The legs use two jointed struts per side and a 48-pixel gait cycle. Paired treads reuse Rivet's gear renderer with V2 hubs. Both drives derive their pose from travel. The chassis lift is applied separately from the clip's bob so scrubbing cannot accumulate offsets.
- [RobotV2Arm](../scenes/robots/v2/RobotV2Arm.tscn) is instanced twice with opposite bend directions. Its two 28-pixel links fold around the elbow. A sliding steel shaft extends to farther targets. The wrist holds a tool mount, two independently pivoted fingers and a contact marker.
- [motion.tres](../assets/robots/v2/motion.tres) contains the five playground clips and a reset pose. [RobotV2Visual.gd](../scripts/robots/v2/RobotV2Visual.gd) resolves the keyed targets into joint angles and layers the fruit between fingers and behind the basket rim.
- [RobotV2Adapter.gd](../scripts/robots/v2/RobotV2Adapter.gd) disables the preview clock and mirrors the live artwork's facing, signed travel, mounted gear, gaze and actual fruit transforms. Ground contact uses the existing 0.39 s pickup event. Tree reach follows Rivet's claw. The original hidden rig still advances the gameplay clock, so the prototype has extra visual overhead on the first helper.

## Verification

Run `python tools/check.py --import RobotV2Test ModularRivetTest RobotSwivelTest RobotGearTest` with the local interpreter. [RobotV2Test](../tests/RobotV2Test.gd) isolates saves and checks all 12 combinations, foot contact, tread rewind, clip playback, mirroring, controls, default selection, profile equality, gear fallback, both ground pickup directions, interrupted reaches and an equipment change while carrying. Recheck the two views at game scale after artwork or motion changes.
