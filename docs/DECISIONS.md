# Decision log

Later explicit design changes take precedence over earlier proposals. See [Roadmap](ROADMAP.md) for unresolved differences.

| Area | Current decision and rationale | Superseded direction |
| --- | --- | --- |
| World | Keep a fixed zoom and three screen widths. A continuous panorama and blended path support horizontal travel. | Infinite expansion, shrinking the world, repeated single-screen scenery and the rejected waterfall/bridge composition. |
| Harvest storage | Rivet reserves space before reaching for fruit and credits the hopper on pickup. The crew can keep working through short rack delays. | Grouping fruit into robot delivery trips or requiring barrel space before picking. |
| Order priority | Apply order demand when the hopper selects fruit for transfer. Keep harvesting independent of customer demand and respect fruit pins and work areas. | Reassigning individual helpers each time an order changes. |
| Special orders | Professor Cog uses the same bottle stock as regular customers so players can choose which order to fill first. | Diverting raw fruit to a separate workshop counter. |
| Bottling | Option A places a dedicated press beside the cooler from the start. The conveyor purchase adds a modular belt and the packing arm. Move nearby equipment to keep the machines at their intended proportions. | Pouring directly from the cooler and squeezing a painted conveyor to fit. |
| Development saves | Progress can be reset during development. Breaking changes may require a new game. Current builds must still save and resume correctly. | Requiring backward compatibility and migrations for every change. |
| Packing | Count each arm release toward a 12-bottle crate. The forklift comes from the far eastern warehouse and returns there with the full crate. Individual bottles remain available to orders. | Removing the truck at a camera edge, paired bottles and a stack derived from current inventory. |
| Robot identity | Rivet is the only constructible chassis. Stable crew IDs keep assignments and equipment independent of nickname and appearance. Legacy Kettles migrate into the same crew. | Separate Kettle and Rivet recipes, inventories and fixed jobs. Kettle's ground arm artwork remains useful. |
| Starting loadout | Two ground claws provide collection immediately. Tree picking, shaking, vacuum and bucket are equipment choices. The right arm selects the task. The bucket adds catching. | Inherent tree picking and a permanent basket. A newly assembled robot can work with no upgrade fitted. |
| Rewards | Fitted parts count as owned. Assembly consumes parts and opens the next reward cycle. Spares can move between robots. | Duplicate construction rewards before completing a set and Kettle-specific future drops. |
| Motion | Mirror on direction changes and animate components separately. Retain the supplied head artwork and reuse expensive geometry. | Full turns, idle swivels, spinning during vacuum bursts and a workshop Turn control. The historical RobotSwivelTest now checks fixed facing. |
| Wildlife | Patrol limits follow the outer trees so expansion changes the hedgehog's route. The stump is home and a refuge. | Fixed middle-screen patrols or a hard stop at the stump. |
| Pip | Keep the perch on the ground beside the still. A second Pip is a debug experiment. | Moving the perch up with purchased platforms. No normal second-Pip purchase exists. |
| Startup | Keep the studio identity launch-only. Animate isolated artwork behind the menu so waiting there cannot run the farm. Reuse the existing save and normal game initialization after confirmation. | Running a live gameplay scene behind the menu would allow unintended progress. |

For future changes, record the decision, the reason and what it replaces. Keep unapproved proposals in the roadmap.
