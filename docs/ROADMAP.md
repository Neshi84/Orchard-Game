# Roadmap and handoff

Check Git before starting a new session. The [game design](GAME_DESIGN.md) describes behavior and the [decision log](DECISIONS.md) explains superseded directions.

## Implemented

- Bounded panoramic world, camera controls, planting and selling, animal homes, fertilizer, den finds and order-driven progression.
- Expandable racks, coordinated Pip deliveries, segment ports, tank storage and a dedicated bottling press.
- Modular conveyor, fixed packing arm and 12-bottle crates with automated forklift pickup from the eastern warehouse. Turn off the Still override in `Game.tscn` to compare with the longer direct-drop belt.
- Modular Rivet, assembly rewards, customization, crew assignments, legacy migrations, animated head variants and rendering optimizations.
- Workshop spacing and close controls, pause/save, debug actions and standalone regression tests.
- Studio splash, animated orchard menu, save checks, fresh-start confirmation and StartupTest.

## Deferred or proposed

- Fox taming was explicitly deferred. Current fox encounters and den rewards do not implement taming.
- Settings includes [sound levels and mute](AUDIO_DESIGN.md). Graphics and gameplay controls remain possible future sections.
- A custom illustrated game title was suggested. The menu currently uses the project name. Additional attachments have no agreed specification.

## Known gaps and open questions

| Observation | Where to check |
| --- | --- |
| Earlier sketches put the orchard, barrels and production on distinct screens. Current equipment and starter trees share the middle. The outer areas include animal homes and planting space. | `Game.tscn`, `Game.planting_error` |
| The attachment catalog is partly data-driven. Reward eligibility depends on an icon entry. New visual mounts can still require explicit wiring. | `AttachmentCatalog.is_reward`, `RivetArtwork.mount`, `RobotGear` |
| The menu probe checks structure, not every nested value. A severely damaged save can still fail during restore. Pause currently offers Save & quit, with no return-to-menu action. | `WorkshopProgress.can_continue`, `OrchardSave.restore`, `PauseMenu` |
| The original `scripts/README.md` predates the current scene graph and economy. | Use [Architecture](ARCHITECTURE.md) and actual scene overrides. |

These observations are not a commitment to implement changes.
