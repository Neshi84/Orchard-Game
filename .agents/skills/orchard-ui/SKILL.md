---
name: orchard-ui
description: Design or fix Orchard Godot Control layouts, menus, HUD, dialogs, workshop panels, focus and input handling.
---

# Change an interface

1. Locate the owning scene and runtime-created controls. Inspect theme overrides in `scenes/Game.tscn`, shared `assets/robot_picker_theme.tres` and [art direction](../../../docs/ART_STYLE.md#visual-language). Scope style changes to the intended controls.
2. Reuse `MenuDialog.gd` for startup dialogs. For the workshop, check `AssemblyBench` page margins, the frame shader, lazy `RobotCustomizer` creation and paused input. Keep background gameplay inactive in the main menu.
3. Trace open, focus, action, cancel and reopen. Check mouse filters, keyboard focus restoration, disabled and pressed states, duplicate connections and click-through to the world.
4. Inspect rendered frames at 1920 × 1080 and a smaller window. Check long names, clipping at curved corners and readable contrast. Pair menu changes with `StartupTest` or workshop changes with `RobotGearTest`. State which interactions and views were actually checked.
