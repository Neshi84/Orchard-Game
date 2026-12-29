# Orchard Game

Current gameplay in the working tree. See [Roadmap](ROADMAP.md) for work that is pending or deferred.

## Playing the orchard

The studio splash leads to Continue, New Game and a placeholder Settings panel. A fresh orchard has zero gold, three mature trees (apple, plum, pear), two Rivets, Pip and three barrels. Choose an order, gather fruit, collect finished bottles and ship the requested stock. Spend gold on planting, equipment and robot tools. Regular deliveries also unlock workshop requests.

The camera spans three fixed screen widths. Pan with A/D, arrow keys or middle drag. F toggles following. The middle holds the starting orchard and equipment. Trees can expand into available space on either side. Crew zones filter work by tree position.

- A normal sapling costs 5 gold and grows for 30 seconds. Placement checks 260 pixels between tree centers, world edges, animal homes and the reserved workshop footprint. Only planted trees can be sold (3 gold). Active harvesting can block a sale.
- Sunburst saplings are earned apples with 1.5× spawn frequency. Fertilizer doubles a tree's spawn clock for 30 seconds.
- Fruit grows, ripens, falls, rots and disappears. Players can click fallen fruit, including rotten fruit before it disappears. Rivet's tools distinguish ripe fruit on trees from fallen fruit.
- Barrels hold five fruit of one kind. Routing favors matching batches. Each extra platform supports three separately purchased barrels. Platforms and barrels cost 5 gold each, up to nine barrels total.
- Pip moves ready batches to available still segments. The tower expands from one to four segments. The conveyor and three tank upgrades are separate purchases. Each tank level buffers two finished batches. Regular orders count collected bottles by fruit type.

## Fruit hopper

Click the wooden hopper between the pear tree and the rack to check its inventory and buy upgrades. New and older orchards receive the basic hopper for free. The three varieties share storage space and keep separate counts.

| Level | Building | Fruit capacity | Fruit per second | Upgrade cost |
| --- | --- | ---: | ---: | ---: |
| 1 | Basic Fruit Hopper | 10 | 1 | Free |
| 2 | Reinforced Hopper | 15 | 1.5 | 10 gold |
| 3 | Mechanical Fruit Crusher | 20 | 2 | 20 gold |
| 4 | Automated Distribution Station | 30 | 4 | 35 gold |

Rivet reserves space before travelling to fruit. Each successful pickup goes straight into the hopper. Rivet can then look for another target without leaving the orchard. Vacuum sweeps and bursts keep their tool limits. A shaker without a bucket drops fruit onto the ground. With a bucket it catches as many as will fit and shakes the rest loose.

Reservations protect fruit being picked, even during a tool change. Cancelling an unfinished reach releases unused space. Helpers wait when every slot is occupied or reserved and resume when a slot opens.

The hopper sends whole fruit to matching barrels or active workshop requests, one fruit per unit. It skips blocked varieties and resumes when a suitable barrel opens. The last upgrade checks two destinations every half second. Manual collection still goes directly to an eligible destination.

Use **Follow orders** in the hopper panel to send fruit needed by the current order first. You can also reach the panel from **Open hopper** on the order scroll. The switch starts on in new orchards. The panel lists fruit in priority order.

The hopper counts finished stock and batches already underway. Among varieties still needed, it favors the fullest compatible barrel, breaking ties in the order shown on the scroll. An accepted workshop request comes next. If none of those varieties can move, the hopper rotates through available fruit. Switching off **Follow orders** uses that rotation for every transfer. Neither setting changes what Rivet picks.

The lamp flashes blue after a pickup, turns amber when waiting for barrels and red when no slots remain. Click to distinguish a full hopper running at maximum speed from a rack with no compatible barrel. Escape or Done returns to the orchard.

## Orders and progression

Choose one of three offers. Active order scrolls can be rolled up. Shipping deducts only the requested stock. Regular pay is one gold per unit plus bonuses.

| Offer | Requirements and rewards |
| --- | --- |
| Quick Sale | 2–4 of one variety, favoring surplus. The opening offer pays 5 gold including its welcome bonus. |
| Town Market or Seed Exchange | Alternates with delivery count. Market takes 8 split across two varieties and pays 2 extra gold. Exchange takes 6–8 of one variety and adds a Sunburst sapling. |
| Harvest Fair | 5–6 of each variety, a 50% bonus rounded up and a festival star. Every third star gives a Sunburst sapling. |

Professor Cog requests **fruit directly** alongside regular orders. Each random threshold of 5–8 regular shipments resets the counter and rolls the next threshold. Requests total 50–70 fruit with at least 10 of each variety. Additional requests queue while one is pending. Collection starts enabled and can be toggled. When both orders need the same variety, routing shares incoming fruit and accounts for batches underway.

Claim one random workshop item instead of gold. Construction parts in inventory or fitted on the blueprint are excluded. The tree claw and bucket can each be awarded once per build cycle. Buying a tool does not consume its reward eligibility. If the pool is exhausted, the claim waits for assembly.

## Rivet and the workshop

First restoration fits the body, steam engine and both legs. Complete the seven sockets with a head and two arms. Drag or double-click matching parts to fit or remove them. Assembly consumes the fitted set, adds another Rivet and resets attachment reward history.

Each robot starts with two ground claws and no bucket. Customize its nickname, paint, cosmetic head and equipment. Removed or displaced upgrades return to a shared drawer. Fitting a spare is free.

Open **Robot bench > Customize > Skin** to switch any Rivet between Original, Bee, Racer and Mossy for free. Bee has honeycomb trim and occasionally takes flight while waiting or travelling. It tucks its boots, hovers for a few seconds and lands in time to pick fruit. Racer has racing stripes, a chrome exhaust and wheels, and Mossy has trailing ivy and daisies. Racer's wheels come with the skin for free and have no speed bonus.

Each helper remembers its own skin and keeps its name, assignment and arm attachments. Bee, Racer and Mossy can equip the tree-picking claw, shaker, vacuum and bucket. They use standard travel and tool speeds. Switch back to Original to restore that robot's paint, head, travel upgrade and engine. Those upgrades stay reserved for the robot while a fixed skin is active.

On Original, choose **Tracks** or **Wheels** in the **Travel upgrade** row. Hover over either style to preview it. Build the upgrade once or fit a spare, then switch styles for free. Each Rivet remembers its choice even if the upgrade goes back in the drawer.

| Equipment | Slot | Gold | Professor Cog reward | Effect |
| --- | --- | ---: | --- | --- |
| Tree-picking claw | Right arm | 15 | Yes | Pick one ripe fruit directly, with or without a bucket. |
| Tree shaker | Right arm | 15 | No | Drop ripe fruit, or catch it with the bucket. |
| Steam vacuum | Right arm | 15 | No | Gather up to three fallen fruits per sweep. |
| Harvest bucket | Left arm | 10 | Yes | Catch fruit from the shaker or tree-picking claw. |
| Travel upgrade (Tracks or Wheels) | Travel | 10 | No | 50% faster travel with either style. |
| Twin-cylinder engine | Engine | 20 | No | 30% faster tool actions. |
| Experimental engine | Engine | 20 | No | Random short speed bursts when ready. Vacuum bursts collect up to ten fruit. |

Choose one right arm and one engine at a time. Helpers harvest freely by default. Pin a fruit or choose a work area in **Manage crew** to limit a helper's search.

See the [attachment catalog](../scripts/assembly/AttachmentCatalog.gd) for tool capabilities and reward eligibility, and [RobotGear](../scripts/assembly/RobotGear.gd) for slot conflicts and spares.

## Wildlife

The hedgehog leaves its stump for 3–5 patrol loops between the outermost trees. Fox contact makes it curl up and retreat. Pigs forage and can leave fertilizer at the pigsty. The fox can steal bottles and bring finds to its den beside the pigsty. Recover dropped finds or search the den for rewards including gold, fertilizer, saplings and lanterns. Squirrels visit mature trees.
