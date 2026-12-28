---
name: orchard-feature
description: Implement or fix Orchard gameplay rules such as planting, fruit routing, orders, wildlife and progression. Use for simulation changes outside the Rivet rig and UI layout.
---

# Change a gameplay rule

1. Write down the trigger, expected state change and one rejection case. Check the relevant rule in [Game design](../../../docs/GAME_DESIGN.md) and any superseded proposal in [Decisions](../../../docs/DECISIONS.md).
2. Trace the signal or callback from `scenes/Game.tscn` through `scripts/Game.gd` to the owner in [Architecture](../../../docs/ARCHITECTURE.md). Inspect inherited fruit and tree scenes before changing a shared default.
3. Keep world mutations with the owner. For collection, check the callback's refusal path before removing a fruit or crediting stock. For deferred actions, recheck targets and reservations after an await.
4. For durable changes follow `OrchardSave.snapshot` and `restore` through `assembly/WorkshopProgress.gd`. Exercise fresh, restored and rejected actions with the mapped tests. Record changed player rules once in game design.
