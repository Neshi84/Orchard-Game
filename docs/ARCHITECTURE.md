# Architecture

Paths below are relative to `scripts/` unless a directory is given. Scene files live in `scenes/`. The logical viewport is 1920 × 1080 with canvas item stretching.

## Entry points and ownership

| Entry | Responsibility |
| --- | --- |
| `project.godot` → `StudioSplash.tscn` → `MainMenu.tscn` | Launch-only logo, skip and timed transition. MainMenu checks save availability and guards scene changes. SettingsMenu and ConfirmationDialog share MenuDialog. MenuButton and SceneTransition supply feedback and fades. |
| `MenuBackground.gd` | Decorative sprites and detached Rivet artwork. The robot shell is freed before entering the scene tree. No game simulation or saving. |
| `Game.tscn` / `Game.gd` | Gameplay composition root. Registers helpers, binds signals and callbacks, owns currency, world arrays, orders, purchases and checkpoint scheduling. Running this scene directly bypasses startup. |
| `WorldCamera.gd`, `SaplingShop.gd`, `Fertilizer.gd` | Bounded navigation and previews, planting and sale UI, temporary tree boosts. Game validates placement and owns the shared sorted tree list. |
| `Tree.gd`, `Fruit.gd` | Spawn points and fruit lifecycle. Collection goes through Game's routing callback, which can refuse a pickup. |
| `Barrel.gd`, `Pip.gd`, `Still.gd` | Batch state, delivery coordination and processing slots. CopperWorkshop, CrystalTank, PipArtwork and BenchConveyor provide visuals. Bottle and BottleCrate handle output and collection. |
| `OrchardOrder.gd`, `OrderPicker.gd`, `OrderScroll.gd` | Offer generation, choice and progress UI. Game owns shipping. `assembly/SpecialOrders.gd` maintains the separate request counter, queue and collection totals. |
| `Pig.gd`, `Hedgehog.gd`, `Fox.gd` | Visitor behavior. Game schedules visits and handles squirrels. Pigsty and FoxDen own home rewards. FoxRig and AnimalAnimationMesh handle animation. |

## Crew and workshop

- `OrchardCrew.gd` assigns work using remaining demand, in-flight batches, available crops and crew restrictions. CrewPanel edits assignments. `Rivet.gd` manages targets, busy state and equipment changes. It delegates travel to `robots/RivetMovement.gd` and execution to GatherTask or PickingTask. Check reservations and revalidate targets after awaits.
- `assembly/AttachmentCatalog.gd` defines slots, capabilities, tasks and optional artwork. RobotGear merges those items with tracks and engines and stores profiles by stable crew ID. RivetArtwork poses the rig. A tool change can cancel an uncommitted reach while held fruit finishes its animation.
- `assembly/RobotCatalog.gd` owns recipes and scene references. PartRewards selects eligible IDs. PartsInventory tracks stored, mounted, newly received and spare items. RobotAssembly consumes fitted parts and emits completion to Game.
- `assembly/AssemblyBench.gd` coordinates restoration, assembly, rewards and RobotCustomizer. Blueprint, PartSlot, PartArt and GearArt render previews and inventory. Previews must not forage.

## Persistence

`assembly/WorkshopProgress.gd` owns the single `user://workshop.cfg` ConfigFile, currently version 4. It writes a temporary file then renames it. LegacyRobots migrates older identities and equipment. `OrchardSave.gd` captures durable world data, jobs, gear, orders and camera state. Transient visitors and animation frames are not replayed exactly.

Continue probes the file without changing it. New Game confirms existing files and sets `Game.fresh_start` to bypass restore. Game installs its snapshot callback after initialization, requests deferred saves and autosaves every eight seconds of gameplay. PauseMenu saves on opening and on Save & quit. Inventory changes also trigger saves.

## Verification

Use the command in [AGENTS.md](../AGENTS.md) with the corresponding `tests/*Test.gd` script.

| Area | Tests |
| --- | --- |
| Startup, saves, crew, orders | StartupTest, OrchardTest |
| Workshop, equipment, migration | WorkshopTest, RobotGearTest, ModularRivetTest |
| Poses, offscreen animation and bursts | RobotSwivelTest, ExperimentalEngineTest |
| Routing and storage | CoordinationTest, CrystalTankTest |
| Wildlife | FoxTest, PigTest |

F3 opens DebugDialog for gold, visitor triggers and a second Pip. The second bird is session-only. Use an isolated save for experiments.
