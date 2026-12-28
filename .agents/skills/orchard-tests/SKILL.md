---
name: orchard-tests
description: Create or diagnose Orchard GUT unit tests, standalone Godot scene tests, save fixtures and failures in the headless runner.
---

# Build a regression case

For isolated rules, extend `GutTest` in `tests/unit/test_*.gd`. Use `test_robot_gear.gd` for examples. Run `python tools/check.py --gut` and verify the discovered cases. See [setup](../../../docs/DEVELOPMENT.md#local-commands) if the addon is missing.

For scene lifecycles, saves or asynchronous interactions, use the standalone fixtures.

1. Choose the closest fixture in the [test map](../../../docs/ARCHITECTURE.md#verification). Reproduce the failure through the owning scene or signal and assert a player-visible consequence or persistent invariant.
2. For a new `tests/*Test.gd`, extend `SceneTree` and defer setup from `_initialize`. Follow `StartupTest` for menu transitions and temporary files, or `CoordinationTest` for simulation setup. Apply the root save rules before tree entry.
3. Control unrelated timers or random inputs only in the fixture. Await the relevant signal or a bounded number of physics ticks. Release nodes, drain queued frees, restore pause state and remove private saves.
4. Exit nonzero on failure. Print a final descriptive line ending in `passed` only on success. Run the named test via `tools/check.py`, then related cases. Diagnose the first script error before extending timeouts. Update the test map for new coverage.
