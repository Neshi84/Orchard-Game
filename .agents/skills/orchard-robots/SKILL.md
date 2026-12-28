---
name: orchard-robots
description: Change Rivet animation, mechanical pivots, attachments, equipment or customization behavior. Use for robot-specific work including interrupted actions and preview poses.
---

# Modify Rivet

Follow the affected path from `scenes/Rivet.tscn`. Use [rig conventions](../../../docs/ART_STYLE.md#sprite-and-rig-conventions) for coordinate systems.

- For poses, trace `RivetArtwork.gd` into `robots/GroundArms.gd`, `RivetHead.gd` or `assembly/GearArt.gd`. Match grip closure to contact in `assets/robot_motion.tres`. Mirror at the boots, keep local pivots and check hand placement during offscreen re-entry.
- For equipment, follow `assembly/AttachmentCatalog.gd` through `RobotGear.toggle` and `Rivet.configure`. The right tool selects the task, the left adds capability. Check displaced spares, reward icon eligibility, pending mounts and stable crew IDs. Reuse the single chassis and existing legacy migration.
- Exercise both facings, swap before contact and while carrying, then inspect the paused blueprint and crew portrait. Previews must stay out of live job assignment. Use `RobotSwivelTest` for fixed facing, `ModularRivetTest` for reach and migration, `RobotGearTest` for transfers or `ExperimentalEngineTest` for bursts.
