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
| `Barrel.gd`, `Pip.gd`, `Still.gd` | Batch state, delivery coordination and processing slots. CopperWorkshop, CrystalTank and PipArtwork provide visuals. Bottle and BottleCrate handle manual collection and the original conveyor. |
| `BottlingStation.gd`, `BenchConveyor.gd`, `ConveyorArtwork.gd` | Press cycle, physical bottle handoff and modular belt rendering. Still owns batch reservations and enables the arm in Game.tscn. |
| `PackingArm.gd`, `PackingDock.gd`, `robots/Forklift.gd`, `Warehouse.gd` | Gripper motion, crate count, pickup trip and warehouse shutter. |
| `BottleInventory.gd`, `CrateInspect.gd` | The inventory sign and paused shelf read `Game.bottle_counts`, already saved as `stock`. Pickups update the sign without disturbing crate animations. Shipping and restoration update the sign and the starter crate. The upgraded dock counts arm releases separately. CrateInspect leaves loose bottles clickable. |
| `OrchardOrder.gd`, `OrderPicker.gd`, `OrderScroll.gd` | Offers and progress use the inventory's bottle artwork. `OrchardOrder.ship` checks and deducts shared stock. Game handles regular sales. `assembly/SpecialOrders.gd` maintains the request counter, requirements and queue. `WorkshopProgress.claim_part` spends bottles and advances the queue before the reward triggers a save. |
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

`GatherTask` and `PickingTask` revalidate targets after reaching. Rivet passes the hopper's reserved pickup callback to `Fruit._get_collected`. Manual clicks use the tree's original callback. Only a successful collection removes the fruit. The one-shot transfer timer sleeps when empty or blocked. Pickups, rack changes and upgrades recheck the outlets. Both paths reuse `Game._route_fruit` and `_best_barrel`. The hopper debits stock only on success. Level four rechecks availability between its two transfers.

The hopper owns **Follow orders**. When enabled, each outlet asks `Game._order_priorities` for remaining demand at transfer time. The panel uses the same list. The hopper skips unavailable options and falls back to its rotation cursor. Changing priority leaves the transfer timer and robot reservations intact.

Tune the four entries in `capacities`, `rates` and `costs` on FruitHopper. Rates are total fruit per second across all lanes. `FruitHopperPanel.gd` uses the crew theme and the shared game purchase callback. `FruitHopperArtwork.gd` listens to station signals and animates the machinery separately from inventory.

### Packing line

The starting press sits at world x 1639. Both cooler variants feed its inlet. Still reserves an active slot and asks BottlingStation for one physical bottle. The child uses one pause-aware tween to raise the glass through the deck, lower the piston to the mouth marker, fill and retract. It returns the same node for manual collection or transport. The fox and audio mix use Still's reference to the press marker.

The conveyor slides under the waiting glass at purchase. BenchConveyor derives the stop and fixed arm mount from the belt length. Three center sections put the stop at x 1752. Drive the tread and rollers from the distance traveled in local pixels. A blocked stop holds the next bottle at the press and wakes on arm clearance or dock availability. The press and conveyor need no idle processing. To compare the direct drop, turn off **Packing Arm** on Still in `Game.tscn`. That path uses two extra sections to reach the crate.

The ready queue holds slot IDs until collection. A batch's `quantity` includes all uncredited bottles. Its transient `sent` count covers bottles at the pickup stop and in the arm. The nozzle takes the earliest batch with `sent < quantity`. A tank transfer moves the entire batch and remaps its queue entry and active slot together.

The belt advances one bottle to the stop and emits `indexed`, releasing the nozzle. The gripper takes the bottle at its mouth marker and clears the stop during the lift. Releasing it increments `PackingDock.packed` and emits `Bottle.collected`, which debits the queue head and credits Game's shared stock. The front board masks the glass until the bottle node is freed. Shipping and loose pickups leave the dock alone.

At capacity the dock blocks the next grip. BottleCrate references the eastern Warehouse in Game.tscn. The temporary forklift runs one pausable tween for the shutter, both drives and the lift. It emits `departed` as the shutter clears and `engaged` after reparenting the actual crate. Once the load clears the dock, the replacement crate settles and emits `available` so the arm can resume. The truck and its load are freed only after the shutter closes. Nothing depends on viewport visibility. A saved full dock restarts the trip on load. The warehouse owns no stock or crew slots.

The station save stores outstanding batches in delivery order and the dock count as `packed`. An in-flight head resumes at the nozzle. Later uncredited bottles refill in sequence. Older saves without the counter start with an empty dock and preserve their stock. A full counter restarts pickup without crediting inventory. Once the replacement arrives, the departing truck is cosmetic and is omitted on reload.

## Persistence

Development saves may be reset when a feature changes the format or world layout. Backward compatibility is optional. Keep current-build round trips working and use temporary saves for automated tests. The version history below describes existing behavior.

`assembly/WorkshopProgress.gd` owns the single `user://workshop.cfg` ConfigFile, currently version 6. It writes a temporary file then renames it. LegacyRobots migrates older identities and equipment. `OrchardSave.gd` captures durable world data, jobs, gear, orders and camera state. Transient visitors and animation frames are not replayed exactly.

Version 6 stores special requests in bottles. On loading versions 1–5, `SpecialOrders.restore` subtracts fruit already delivered and rounds each remaining variety up to whole bottles at five fruit per bottle. A completed request stays claimable for zero bottles. The delivery counter and queued requests survive. The old collection toggle and alternating fruit routing flag are obsolete. All spendable bottles remain in `stock`.

Versions 1 through 4 default to a free empty hopper. Version 5 stores the level, fruit counts, rotation index and remaining transfer time in `hopper`. The tree credits any detached fruit still in a claw or bucket to the saved stock exactly once and omits it from the saved tree. Unused reservations are discarded. Loading an older version 5 save adds any `cargo` to stock, even if its helper is gone. New saves keep that field empty for compatibility.

The existing orchard-level `follow` preference now maps to `hopper.following`. `OrchardCrew.restore_job` maps the retired follow mode (0) to free harvest (1) and preserves pinned fruit IDs (2–4) and work areas.

Continue probes the file without changing it. New Game confirms existing files and sets `Game.fresh_start` to bypass restore. Game installs its snapshot callback after initialization, requests deferred saves and autosaves every eight seconds of gameplay. PauseMenu saves on opening and on Save & quit. Inventory changes also trigger saves. After a successful file replacement, `WorkshopProgress.saved` clears any pending checkpoint. A failed immediate save leaves the pending request intact. Later edits can schedule another save in the same frame.

RobotCustomizer updates nicknames immediately in the profile. It requests a checkpoint after 0.3 seconds without a change, or sooner when the field loses focus, the selected robot changes or the page closes. The timer runs while the workshop pauses gameplay. A successful save during typing includes the latest name and stops the timer.

## Verification

See [audio design and validation](AUDIO_DESIGN.md) for cue ownership, limits and asset generation. Game owns one spatial WorkshopMix. Game and MainMenu each use InterfaceAudio for paused UI and `user://audio.cfg`, separate from the orchard snapshot. The production bus layout lives in `default_bus_layout.tres`. Run `tools/AudioPreview.tscn` for a disposable orchard and press B for the original sounds or R for the live mix.

Use the [development commands](DEVELOPMENT.md#local-commands) with the corresponding `tests/*Test.gd` name. The separate GUT suite in `tests/unit/` covers isolated rules.

| Area | Tests |
| --- | --- |
| Sound timing, camera rejection, simultaneous harvests and fills, voice budget and bus cleanup | AudioPreviewTest |
| Sound sliders, persistence, pause navigation, rewards, robot variants and resumed filling | AudioSettingsTest |
| Startup, saves, crew, shared order stock and reward deductions | StartupTest, OrchardTest |
| Bottle inventory, crate and keyboard input, order deductions and saved surplus | BottleInventoryTest |
| Press stroke and pause for each bottle shape, hand collection, belt lengths, purchase with waiting glass, blocked line, gripper pause, tank transfer, partial saves, full crate dispatch, shipping, warehouse view, off-camera return, shutter closure and direct drop | PackingTest |
| Workshop, fruit request migration, equipment and legacy robots | WorkshopTest, RobotGearTest, ModularRivetTest |
| Skin and drive selection, Bee flight and landing, locked upgrades, crew portraits, save fallback and tool swaps during harvest | RobotSkinTest |
| Right arm, bucket, engine and tracks slot conflicts | `--gut` · [test_robot_gear.gd](../tests/unit/test_robot_gear.gd) |
| Poses, offscreen animation and bursts | RobotSwivelTest, ExperimentalEngineTest |
| Experimental V2 styles and drives, playground controls, default selection, fallback and pickup timing | RobotV2Test |
| Routing, order priority across both outlets, crew assignments and storage | CoordinationTest, CrystalTankTest |
| Hopper reservations, refusals, priority fallback, upgrades, transfer lanes, legacy cargo | `--gut` · [test_fruit_hopper.gd](../tests/unit/test_fruit_hopper.gd) |
| Direct pickups, fractional destinations, expired targets, interrupted tools, concurrent reservations, full racks, UI purchases, save migration and conservation with 2, 8 and 24 helpers | HopperTest |
| Wildlife | FoxTest, PigTest |

F3 opens DebugDialog for gold, visitor triggers and a second Pip. The second bird is session-only. Use an isolated save for experiments.
