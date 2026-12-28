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

- `OrchardCrew.gd` assigns work using remaining demand, in-flight batches, available crops and crew restrictions. CrewPanel edits assignments. `Rivet.gd` manages targets, busy state and equipment changes. It delegates travel to `robots/RivetMovement.gd` and execution to GatherTask or PickingTask. Check reservations and revalidate targets after awaits. Game computes storage availability per variety and ground claims within one synchronous search. Each new search sees the latest changes. Shakers reserve ripe fruit on a tree.
- `assembly/AttachmentCatalog.gd` defines slots, capabilities, tasks and optional artwork. RobotGear merges those items with tracks and engines and stores profiles by stable crew ID. A tool change can cancel an uncommitted reach while held fruit finishes its animation.
- `RobotGear.SKINS` defines the per-helper `skin` field. Missing and unknown values fall back to `original`. RobotGear permits only catalog attachments on fixed skins. Rivet keeps the complete equipment list for ownership and task continuity, applying just the arm slots while skinned. The paused preview uses the same configuration path.
- `RivetArtwork.gd` captures body and effect poses during physics, before tool tweens advance. Visible layers redraw for the final pose of a frame. The shadow, stack and gauge reuse their drawings. GearArt creates track, engine and vacuum layers on first display. Fixed shapes move by transform. Changes in charge redraw the coil housing. Off-camera clocks and pickup coordinates still advance. Pausing flushes pending poses for planting camera moves.
- `CrystalTank.gd` separates animated glass and counter effects from the slots and brass frame. The tank, den effects, sleeping pig and perched Pip skip off-camera drawing work. Keep their visual bounds large enough for effects, and keep flight, contact and animal behavior independent of camera position.
- `assembly/RobotCatalog.gd` owns recipes and scene references. PartRewards selects eligible IDs. PartsInventory tracks stored, mounted, newly received and spare items. RobotAssembly consumes fitted parts and emits completion to Game.
- `assembly/AssemblyBench.gd` coordinates restoration, assembly and rewards. It builds RobotCustomizer on first use. Blueprint disables hidden portraits and animates visible ones while paused. Previews must not forage. Registered helpers use the shared crew panel. Standalone pickers build choices on first click.

### Picking and storage

Rivet reserves a target during travel. After the reach, `GatherTask._take` or `PickingTask.execute` rechecks the current task and target. At contact, `Fruit._get_collected` calls the tree's collection callback, which routes to `Game._route_fruit`. Only a successful route removes the fruit. If the last space filled during the animation, ground fruit stays put and a held fruit falls. Special collection requests a checkpoint immediately. A normal barrel pickup is captured by the next save.

## Persistence

`assembly/WorkshopProgress.gd` owns the single `user://workshop.cfg` ConfigFile, currently version 4. It writes a temporary file then renames it. LegacyRobots migrates older identities and equipment. `OrchardSave.gd` captures durable world data, jobs, gear, orders and camera state. Transient visitors and animation frames are not replayed exactly.

Continue probes the file without changing it. New Game confirms existing files and sets `Game.fresh_start` to bypass restore. Game installs its snapshot callback after initialization, requests deferred saves and autosaves every eight seconds of gameplay. PauseMenu saves on opening and on Save & quit. Inventory changes also trigger saves. After a successful file replacement, `WorkshopProgress.saved` clears any pending checkpoint. A failed immediate save leaves the pending request intact. Later edits can schedule another save in the same frame.

RobotCustomizer updates nicknames immediately in the profile. It requests a checkpoint after 0.3 seconds without a change, or sooner when the field loses focus, the selected robot changes or the page closes. The timer runs while the workshop pauses gameplay. A successful save during typing includes the latest name and stops the timer.

## Verification

Use the [development commands](DEVELOPMENT.md#local-commands) with the corresponding `tests/*Test.gd` name. The separate GUT suite in `tests/unit/` covers isolated rules.

| Area | Tests |
| --- | --- |
| Startup, saves, crew, orders | StartupTest, OrchardTest |
| Workshop, equipment, migration | WorkshopTest, RobotGearTest, ModularRivetTest |
| Skin selection, locked upgrades, crew portraits, save fallback and tool swaps during harvest | RobotSkinTest |
| Right arm, bucket, engine and tracks slot conflicts | `--gut` · [test_robot_gear.gd](../tests/unit/test_robot_gear.gd) |
| Poses, offscreen animation and bursts | RobotSwivelTest, ExperimentalEngineTest |
| Experimental V2 styles and drives, playground controls, default selection, fallback and pickup timing | RobotV2Test |
| Routing and storage | CoordinationTest, CrystalTankTest |
| Wildlife | FoxTest, PigTest |

F3 opens DebugDialog for gold, visitor triggers and a second Pip. The second bird is session-only. Use an isolated save for experiments.
