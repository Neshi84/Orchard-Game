# Architecture

Paths below are relative to `scripts/` unless a directory is given. Scene files live in `scenes/`. The logical viewport is 1920 × 1080 with canvas item stretching.

## Entry points and ownership

| Entry | Responsibility |
| --- | --- |
| `project.godot` → `StudioSplash.tscn` → `MainMenu.tscn` | Launch-only logo, skip and timed transition. MainMenu checks save availability and guards scene changes. SettingsMenu and ConfirmationDialog share MenuDialog. MenuButton and SceneTransition supply feedback and fades. SceneTransition requests large textures during the logo and confirmed game fade. Scripts and scenes load on the main thread. |
| `MenuBackground.gd` | Decorative sprites and detached Rivet artwork. The robot shell is freed before entering the scene tree. No game simulation or saving. |
| `Game.tscn` / `Game.gd` | Gameplay composition root. Registers helpers, binds signals and callbacks, owns currency, world arrays, orders, purchases and checkpoint scheduling. Running this scene directly bypasses startup. |
| `WorldCamera.gd`, `SaplingShop.gd`, `Fertilizer.gd` | Bounded navigation and previews, planting and sale UI, temporary tree boosts. Game validates placement and owns the shared sorted tree list. |
| `Tree.gd`, `Fruit.gd` | Spawn points and fruit lifecycle. Collection goes through Game's routing callback, which can refuse a pickup. |
| `Barrel.gd`, `Pip.gd`, `Still.gd` | Batch state, delivery coordination and processing slots. CopperWorkshop, CrystalTank, PipArtwork and BenchConveyor provide visuals. Bottle and BottleCrate handle output and collection. |
| `OrchardOrder.gd`, `OrderPicker.gd`, `OrderScroll.gd` | Offer generation, choice and progress UI. Game owns shipping. `assembly/SpecialOrders.gd` maintains the separate request counter, queue and collection totals. |
| `Pig.gd`, `Hedgehog.gd`, `Fox.gd` | Visitor behavior. Game schedules visits and handles squirrels. Pigsty and FoxDen own home rewards. FoxRig and AnimalAnimationMesh handle animation. |

## Crew and workshop

The [experimental V2 visual](ROBOT_V2.md) has an isolated playground. In a debug run with `-- --robot-v2`, Game attaches its adapter to the first helper after restoration. Rivet still owns the task, contact timing and saved profile.

- `OrchardCrew.gd` applies fruit pins and work areas from CrewPanel. It also counts batches underway for the order scroll and hopper. `Rivet.gd` manages targets, pickup reservations, busy state and equipment changes. It delegates travel to `robots/RivetMovement.gd` and execution to GatherTask or PickingTask. Each synchronous search sees the latest receiving capacity and ground claims. Shakers reserve ripe fruit on a tree.
- Rivet stores the approach point at `Vector2` precision so the final step can reach it. Only an empty search starts the retry delay. If a target disappears during travel, the robot releases its slot and searches again on the next physics tick.
- `assembly/AttachmentCatalog.gd` defines slots, capabilities, tasks and optional artwork. RobotGear merges those items with tracks and engines and stores profiles by stable crew ID. A tool change can cancel an uncommitted reach while held fruit finishes its animation.
- `RobotGear.SKINS` defines the per-helper `skin` field. Missing and unknown values fall back to `original`. RobotGear permits only catalog attachments on fixed skins. Rivet keeps the complete equipment list for ownership and task continuity, applying just the arm slots while skinned. The paused preview uses the same configuration path.
- Each live Bee advances its own `robots/BeeFlight.gd` clock. Flight shifts the artwork, hit area and task badge together. The robot root and shadow stay on the ground. Time to the target controls descent. A reach that starts mid-hover uses the landing position for tool contact.
- The travel upgrade keeps the `tracks` equipment and spare ID. Each profile stores a separate `drive_style` of `tracks` (default and fallback) or `wheels`. Changing it updates the artwork without replacing the task or moving inventory. Only the fitted upgrade determines the travel bonus.
- `RivetArtwork.gd` captures body and effect poses during physics, before tool tweens advance. Visible layers redraw for the final pose of a frame. The shadow, stack and gauge reuse their drawings. GearArt creates track, engine and vacuum layers on first display. Fixed shapes move by transform. Changes in charge redraw the coil housing. Off-camera clocks and pickup coordinates still advance. Pausing flushes pending poses for planting camera moves.
- `CrystalTank.gd` separates animated glass and counter effects from the slots and brass frame. The tank, den effects, sleeping pig and perched Pip skip off-camera drawing work. Keep their visual bounds large enough for effects, and keep flight, contact and animal behavior independent of camera position.
- `assembly/RobotCatalog.gd` owns recipes and scene references. PartRewards selects eligible IDs. PartsInventory tracks stored, mounted, newly received and spare items. RobotAssembly consumes fitted parts and emits completion to Game.
- `assembly/AssemblyBench.gd` coordinates restoration, assembly and rewards. It builds RobotCustomizer on first use. Blueprint disables hidden portraits and animates visible ones while paused. Previews must not forage. Registered helpers use the shared crew panel. Standalone pickers build choices on first click.

### Picking and storage

`FruitHopper.gd` tracks shared storage and reservations by crew ID. Free space equals capacity minus stored fruit and reservations. At pickup, `accept_pickup` converts one reserved slot directly into stock of the same variety. Cancelling a target releases unused slots. When space becomes available, `space_opened` wakes waiting helpers.

`GatherTask` and `PickingTask` revalidate targets after reaching. Rivet passes the hopper's reserved pickup callback to `Fruit._get_collected`. Manual clicks use the tree's original callback. Only a successful collection removes the fruit. The one-shot transfer timer sleeps when empty or blocked. Pickups, rack changes, upgrades and special requests recheck the outlets. Both paths reuse `Game._route_fruit` and `_best_barrel`. The hopper debits stock only on success. Level four rechecks availability between its two transfers.

The hopper owns **Follow orders**. When enabled, each outlet asks `Game._order_priorities` for remaining demand at transfer time. The panel uses the same list. The hopper skips unavailable options and falls back to its rotation cursor. Changing priority leaves the transfer timer and robot reservations intact.

Tune the four entries in `capacities`, `rates` and `costs` on FruitHopper. Rates are total fruit per second across all lanes. `FruitHopperPanel.gd` uses the crew theme and the shared game purchase callback. `FruitHopperArtwork.gd` listens to station signals and animates the machinery separately from inventory.

## Persistence

`assembly/WorkshopProgress.gd` owns the single `user://workshop.cfg` ConfigFile, currently version 5. It writes a temporary file then renames it. LegacyRobots migrates older identities and equipment. `OrchardSave.gd` captures durable world data, jobs, gear, orders and camera state. Transient visitors and animation frames are not replayed exactly.

Versions 1 through 4 default to a free empty hopper. Version 5 stores the level, fruit counts, rotation index and remaining transfer time in `hopper`. The tree credits any detached fruit still in a claw or bucket to the saved stock exactly once and omits it from the saved tree. Unused reservations are discarded. Loading an older version 5 save adds any `cargo` to stock, even if its helper is gone. New saves keep that field empty for compatibility.

The existing orchard-level `follow` preference now maps to `hopper.following`. `OrchardCrew.restore_job` maps the retired follow mode (0) to free harvest (1) and preserves pinned fruit IDs (2–4) and work areas.

Continue probes the file without changing it. New Game confirms existing files and sets `Game.fresh_start` to bypass restore. Game installs its snapshot callback after initialization, requests deferred saves and autosaves every eight seconds of gameplay. PauseMenu saves on opening and on Save & quit. Inventory changes also trigger saves. After a successful file replacement, `WorkshopProgress.saved` clears any pending checkpoint. A failed immediate save leaves the pending request intact. Later edits can schedule another save in the same frame.

RobotCustomizer updates nicknames immediately in the profile. It requests a checkpoint after 0.3 seconds without a change, or sooner when the field loses focus, the selected robot changes or the page closes. The timer runs while the workshop pauses gameplay. A successful save during typing includes the latest name and stops the timer.

## Verification

Use the [development commands](DEVELOPMENT.md#local-commands) with the corresponding `tests/*Test.gd` name. The separate GUT suite in `tests/unit/` covers isolated rules.

| Area | Tests |
| --- | --- |
| Startup, saves, crew, orders | StartupTest, OrchardTest |
| Workshop, equipment, migration | WorkshopTest, RobotGearTest, ModularRivetTest |
| Skin and drive selection, Bee flight and landing, locked upgrades, crew portraits, save fallback and tool swaps during harvest | RobotSkinTest |
| Right arm, bucket, engine and tracks slot conflicts | `--gut` · [test_robot_gear.gd](../tests/unit/test_robot_gear.gd) |
| Poses, offscreen animation and bursts | RobotSwivelTest, ExperimentalEngineTest |
| Experimental V2 styles and drives, playground controls, default selection, fallback and pickup timing | RobotV2Test |
| Routing, order priority across both outlets, crew assignments and storage | CoordinationTest, CrystalTankTest |
| Hopper reservations, refusals, priority fallback, upgrades, transfer lanes, legacy cargo | `--gut` · [test_fruit_hopper.gd](../tests/unit/test_fruit_hopper.gd) |
| Direct pickups, fractional destinations, expired targets, interrupted tools, concurrent reservations, full racks, UI purchases, save migration and conservation with 2, 8 and 24 helpers | HopperTest |
| Wildlife | FoxTest, PigTest |

F3 opens DebugDialog for gold, visitor triggers and a second Pip. The second bird is session-only. Use an isolated save for experiments.
