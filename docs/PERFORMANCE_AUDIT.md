# Orchard Game performance audit

27 December 2026 · `master` at `2da32ef` · Godot 4.7.1 stable (`a13da4feb`)

**Both passes complete.** In the latest 24-robot comparison the median fell from 15.80 to 6.26 ms. See the [second pass](#second-pass) for the latest results and [first pass](#first-pass) for the initial changes. Baselines and original recommendations below describe the unmodified checkout.

[Baselines](#baselines) · [Findings](#findings-and-proposed-changes) · [Roadmap](#prioritized-roadmap) · [Verification](#verification-strategy) · [Reproduction](#reproduction)

## Second pass

The first pass still missed the frame budget in the largest orchard. Isolated tests traced much of the remaining cost to rebuilding the same circles, outlines and polygons each frame. This pass keeps those shapes on Godot canvas items and updates the parts that move or change color.

### Real-time results

Three pairs of runs alternated between a snapshot of the first pass and the final code. Each process ran the same three orchards in order, with a centered camera, 420 warm-up ticks and 360 measured physics ticks per orchard. Measurements used the [same Windows PC and display settings](#measurement-conditions). Times are the median of three per-run statistics in milliseconds. The last two columns pool the frame counts.

| Orchard | Median before / after | p95 before / after | p99 before / after | Over 16.67 ms before | Over 16.67 ms after |
| --- | ---: | ---: | ---: | ---: | ---: |
| 3 trees, 2 basic robots | 4.15 / 3.51 | 6.50 / 6.04 | 7.55 / 7.25 | 0 / 4,085 | 0 / 4,551 |
| 11 trees, 8 mixed robots | 7.74 / 4.77 | 10.17 / 7.25 | 13.25 / 8.80 | 0 / 2,267 | 0 / 3,542 |
| 11 trees, 24 mixed robots | 15.80 / 6.26 | 24.89 / 10.45 | 32.59 / 11.95 | 404 / 1,076 | 0 / 2,689 |

At 24 robots, per-run medians ranged from 15.78 to 15.85 ms before and 5.41 to 6.78 ms after. The earlier first-pass series below recorded a lower p95 for the same code. Camera occupancy, idle gestures and real-time scheduling vary, so use the paired trials within each series for comparisons. All three updated center-view p95 times were below 11 ms. This does not guarantee 60 fps on a release build or through every transition.

**Moving camera.** A separate fixed-step run used 11 trees, 24 mixed robots, a fully upgraded tank, three den lanterns and one stored reward. After 420 warm-up frames the camera swept both ends of the orchard and returned to center over 600 frames. Median time fell from 29.51 to 9.15 ms, p95 from 42.60 to 12.33 ms and frames over budget from 484 to 1. The slowest updated frame took 38.26 ms. Both runs ended with 69 active fruit, 30 on the ground. A repeat with the [standalone probe](#reproduction) recorded a 9.52 ms median and 13.58 ms p95, with 2 of 600 frames over budget.

### Rendering changes and costs

- [RivetArtwork](../scripts/RivetArtwork.gd) keeps the shadow, stack and dial needle in their original paint order. For 16 stationary robots, median frame time fell from 7.74 to 2.74 ms. Disabling body redraws in the original probe gave 2.67 ms.
- [GearArt](../scripts/assembly/GearArt.gd) rotates the engine wheel, redraws the housing when charge changes and repositions the vacuum fittings around the live intake. The arc, flexible hose, sparks and suction lines keep their animation. In separate groups of eight attachments, median frame time fell from 10.73 to 2.65 ms for experimental engines and from 9.44 to 2.40 ms for vacuums. Draw calls stayed at 288 and 232 respectively. With four of each at full charge and suction, the median fell from 11.21 to 2.75 ms. These single-run probes include the cost of the empty scene, typically 1.4 to 2.3 ms.
- [CrystalTank](../scripts/CrystalTank.gd) keeps the brass and slots between content changes, expansion and arrival effects. Its bubbles and full indicator still animate. [FoxDen](../scripts/FoxDen.gd) draws changing decorations or eyes, clearing them when needed. In isolated off-camera tests each went from 125 redraws in 125 frames to zero while time advanced. The magnified full tank went from 6.70 to 3.81 ms in view. The decorated den still cost about 5 ms in view. Experiments moving individual bubble and lantern drawings changed edge pixels, so they were discarded.
- [Pig](../scripts/Pig.gd) avoids unchanged shader writes and skips sleep letters outside the camera. This removed all 120 off-camera redraws in 120 frames. [Game](../scripts/Game.gd) stops counting at the third fallen fruit and the pig scans active fruit in order without allocating filtered arrays. [PipArtwork](../scripts/PipArtwork.gd) skips settled, unseen poses while maintaining blink timing and flight contacts. A thousand off-camera perch updates took about 0.71 ms versus 5.04 ms. Visible updates took 5.79 ms versus 4.96 ms per thousand. The additional visibility check costs less than a microsecond per visible update in this probe.

**Node and memory tradeoff.** Each robot has three extra body layers. First use adds one flywheel, three more layers for an experimental engine and five for a vacuum. Six groups of four mixed robots add 132 layers in total. They are reused on subsequent equipment changes and freed with the owner. Upgraded tanks use two extra nodes. In the 24-robot real-time samples, median end counts rose from 2,216 to 2,343 nodes including variable fruit and effects. Median draw calls rose from 931 to 1,042 while viewport GPU time fell from 5.53 to 3.23 ms.

Godot reported a drop in total video allocations from 620 to 585 MiB and in texture allocations from 328.4 to 326.2 MiB at the end of the 24-robot windows. In a separate trace the end buffer reading went from 10.26 to 9.51 MiB. The full camera sweep ended at 328.5 MiB of textures in both versions. A launch probe sampled through one second after entering the game and saw the same 338 MiB maximum texture reading in both versions. Maximum sampled video allocations fell from 494 to 478 MiB. Frame sampling can miss peaks during blocking loads. There is no evidence of a lasting texture reduction. Assets, atlas coordinates and imports remain unchanged.

### Saves and verification

- [RobotCustomizer](../scripts/assembly/RobotCustomizer.gd) updates the profile immediately and requests one checkpoint after 300 ms without edits. Focus loss, changing robots and closing the page flush the request. Other successful saves cancel it. In a populated headless orchard, changing the nickname every other frame for 40 edits caused 40 captures before and one after. Median edit-frame time fell from 5.01 to 0.12 ms. The final write still costs time. A crash while typing or before the delayed checkpoint could lose those recent name edits. Normal pause and quit saves stay synchronous.
- All 11 headless test scripts passed. New checks cover reused layers, equipment switches, charge effects, off-camera clocks and redraws, and nickname persistence while paused. **31 rendered frames matched pixel for pixel** across the menu, game, workshop, both robot facings, attachments, tank, den, pig and Pip. These samples cover re-entry and contact effects without testing every possible pose.
- A five-minute headless simulation ran 11 trees, eight mixed robots, maximum tank capacity and three lanterns. It moved the camera, checkpointed to a private file every 30 simulated seconds and reloaded at 90, 180 and 270 seconds. All reloads preserved crew, tree and upgrade counts. Across ten samples the game had 111 to 140 active fruit, 1,447 to 1,509 nodes, 362.2 to 362.9 MiB of static memory and zero orphan nodes. Only the root remained after teardown.
- Release performance is unverified. No local export preset or release templates were available. The moving-camera outlier and blocking portion of startup are worth checking on the target build before changing more systems.

## First pass

These results compare the original checkout with the first set of optimizations, before the second pass above. The baseline, findings and roadmap below preserve the original evidence and priorities for comparison. Measurements use the same machine, editor executable, renderer and resolution as the baseline.

### Real-time comparison

Three alternating original and updated runs used fresh processes. Each process ran the starter orchard, then 11 trees with eight mixed robots, then 11 trees with 24 mixed robots. Each scenario warmed up for 420 physics ticks and sampled at least 360 ticks. The table gives the median of the three per-run values in milliseconds. The last column pools all measured frames across the three runs. Frame counts differ because the original game often ran several physics ticks before presenting another frame.

| Orchard | Median before → after | p95 before → after | p99 before → after | Frames over 16.67 ms before → after |
| --- | ---: | ---: | ---: | ---: |
| 3 trees, 2 basic | 4.06 → 4.29 | 7.44 → 6.37 | 8.68 → 7.50 | 0 / 4,206 → 0 / 4,104 |
| 11 trees, 8 mixed | 28.20 → 7.70 | 75.86 → 9.96 | 89.32 → 11.26 | 434 / 489 → 0 / 2,288 |
| 11 trees, 24 mixed | 239.56 → 15.01 | 357.32 → 19.16 | 364.21 → 25.16 | 135 / 135 → 178 / 1,230 |

The eight-robot medians ranged from 27.84–35.21 ms before and 7.70–7.77 ms after. The 24-robot medians ranged from 233.72–243.09 ms before and 13.72–15.06 ms after. Catch-up amplifies the original cost, so these ratios apply to this scene and hardware. **24 mixed robots still missed the 60 Hz budget in 14.5% of frames.** The starter median increased by 0.22 ms, with overlapping ranges (4.04–4.25 and 4.19–4.30 ms). Its p95 improved. Fruit counts and camera occupancy vary slightly with real-time scheduling.

With 24 mixed robots the median of the end-of-window video memory readings fell from **1,212 to 624 MiB**. Texture memory stayed at 328.4 MiB. These are Godot allocation counters on integrated graphics, with no measurement of peak or dedicated VRAM use. Median viewport GPU time fell from 7.83 to 5.05 ms. Median draw calls went from 904 to 987. The gain came primarily from spending less time rebuilding geometry and repeating physics work during slow frames. In a separate 361-tick trace the updated game issued 4,534 body and 2,778 foreground draw callbacks across 376 frames. The original trace recorded 8,640 each across 45 frames in 360 ticks. One updated right-hand camera run took 4.13 ms median and 8.47 ms p95.

### What changed

- **Robot drawing.** [RivetArtwork](../scripts/RivetArtwork.gd) captures the body, arm, gauge, bucket, leaf and glint before physics tweens move the tool. It requests the latest visible pose once per render update. Grip changes redraw the local tool, and empty foreground layers clear once. Camera checks include extended attachments. Animation, movement, suction coordinates and held fruit still advance off camera. Pausing flushes pending drawings because the planting camera can still move.
- **Moving tracks.** [GearArt](../scripts/assembly/GearArt.gd) keeps the band and five wheel drawings after first use and redraws the moving links. This costs six nodes per rig that has displayed tracks. In an isolated fixed-step test of eight moving tracks at 2.5 pixels per tick, median wall time fell from **27.39 to 2.67 ms** with a median of 568 draw calls per frame in both cases. The empty scene was around 2 ms. This test used 60 warm-up and 120 measured frames. Eight isolated experimental engines and eight vacuums each still cost around 9–11 ms including the empty scene. These timings prompted the second pass.
- **Ground fruit and crew.** [Game](../scripts/Game.gd) reads active fruit directly and computes eligibility by tree, capacity by variety and other helpers' ground claims within one search. It preserves actual fruit positions, strict ties and live checks at contact. [OrchardCrew](../scripts/OrchardCrew.gd) reuses current delivery counts within one refresh and skips assigning unchanged badge text and resetting its size. No scheduling intervals changed.
- **Persistence.** [WorkshopProgress](../scripts/assembly/WorkshopProgress.gd) signals a successful file replacement. An immediate save satisfies earlier pending requests. Later edits still schedule a checkpoint. Reward claims keep a pending request for a failed write and account for a change in scroll state. The file format, synchronous pause and quit behavior, and eight-second interval are unchanged.
- **Workshop and popup.** [AssemblyBench](../scripts/assembly/AssemblyBench.gd) creates the customization page on first open. [Blueprint](../scripts/assembly/Blueprint.gd) suspends hidden portraits and keeps the preview controller from foraging. [RobotFruitPicker](../scripts/RobotFruitPicker.gd) builds three choices only for a standalone popup. Two registered helpers and the unopened bench start with 187 fewer nodes. The tradeoff is a slower first customization click.
- **Loading.** [SceneTransition](../scripts/SceneTransition.gd) requests selected large textures during the existing [logo](../scripts/StudioSplash.gd) and after a confirmed [menu](../scripts/MainMenu.gd) choice. If a request fails, the scene can still load the texture normally. Gameplay resources are not requested while waiting for a menu choice. Keep these short file lists aligned with the referenced art. An experiment loading entire scenes on worker threads exposed a Rivet catalog preload cycle and a shutdown hang. The implemented approach keeps scripts and scenes on the main thread.

### Additional measurements and limits

- **Fixed-step graphics.** A single updated 420 + 360 frame pass took 4.66 ms at the starter median, 9.17 ms with eight mixed helpers, 16.47 ms with 24 mixed helpers in the middle and 5.22 ms on the right. The 24-robot views ended with the same 51 fruits and 20 busy or targeting robots. The fixed-step 24-robot middle p95 was 22.64 ms.
- **Search and dispatch.** In the same 11-tree populated benchmark, the sequential batch took 0.18, 0.79 and 2.57 ms for 2, 8 and 24 helpers, down from 0.86, 5.48 and 30.92 ms. At 24, follow-order searches took 1.28 ms, blocked searches 0.39 ms and a separate crew refresh 1.34 ms. In the headless basic 24-helper trace, the highest per-frame total for ground searches dropped from 14.47 to 1.45 ms. Both traces made 1,564 searches and collected 25 fruits during 1,800 measured frames. The free-harvest maximum fell from 20.94 to 2.11 ms.
- **Selection check.** A separate headless comparison used 11 trees, 24 mixed helpers and 121 fruits. It varied crew zones, varieties, claims, positions and storage across 2,880 calls. Every selected node, including null results, matched the original filtered search evaluated against the same state.
- **Saves.** A paid track purchase went from two captures to one at all three crew sizes. The 24-robot test took 4.10 ms per save and 78.41 ms for warm restoration, compared with 4.02 and 105.65 ms. Single-save time is essentially unchanged. The gain is avoiding duplicate writes and constructing less UI on load.
- **Redraws and UI.** Each of the four 24-robot off-camera groups recorded zero draw callbacks on the monitored artwork layers across 300 headless frames. The closed portrait clock advanced 0 s over 120 physics ticks. After 51 further customization cycles, inventory listeners stayed at two and orphan nodes at zero.
- **Regression checks.** All 11 Godot 4.7.1 headless test scripts passed with no script errors. New checks cover claim order, displaced and rotten fruit, full storage, paused and hidden previews, standalone choices, off-camera clocks, foreground clearing, later edits, failed immediate saves and reward checkpoints. Eight 1080p captures matched the original pixel for pixel. They cover five rig frames at ticks 10, 30, 48, 72 and 90, the menu, orchard and paused customization page. Both facings and four equipment sets were present. This sample does not cover every action or camera position.
- **Lifecycle.** With 11 trees and eight mixed robots, the five-minute simulated session reported 1,432–1,510 nodes, 122–142 active fruits, 363.9–365.1 MiB static memory and zero orphan nodes across ten samples. Only the root remained after teardown. The first exit produced an outstanding resource warning. A repeat with the audio drain described below exited cleanly.

- **Opening the bench.** In a headless test with one cold entry and five warm entries, median warm game tree entry fell from 43.78 to 31.06 ms. The first Customize call rose from 3.93 to 13.83 ms. Reopening took about 3 ms. These are synchronous method times, excluding subsequent drawing. The customization page is retained on dismissal.
- **Transitions.** A separate 1080p probe let splash requests run for 3.3 s, then loaded the menu with persistence disabled. One original run took 1.38 s from the end of the logo to the first rendered menu frame. Two updated runs took 0.91 and 1.00 s. With no warm-up the updated run took 1.29 s. Starting a new game took 2.04 s in the original run and 1.81–1.85 s in the two updated runs from click to the first rendered game frame, including the fade to black. The first frame can still be covered by the incoming fade. These are indicative samples, with the OS file cache uncontrolled. The loader can still block at handoff.
- **Scope.** No texture imports, assets, shaders, gameplay tuning, growth clocks, save IDs, physics frequency or dependencies changed. Retain the original tree, wildlife and animation systems. The next useful measurement is a release export on target hardware, with the camera moving through a dense upgraded crew. Inspect remaining slow frames before pursuing further rendering changes.

## What mattered most in the original build

- **Robot artwork is the first priority.** At 1080p the starter orchard took 4.66 ms per frame at the median in the fixed-step run. Eight mixed Rivets took 23.06 ms and 24 took 52.18 ms. In real time, the 24 mixed robots redrew their bodies eight times per rendered frame during physics catch-up. Idle rigs also reproduce the slowdown without fruit or task scheduling.
- **Ground searches cause separate spikes.** In a 21.05 ms headless frame, 24 searches took 14.47 ms. The mean search cost over that run was only 0.32 ms per frame. Optimizing the average alone would miss this.
- **Tree growth looks inexpensive at the tested scale.** Going from 3 to 11 mature trees with the same two helpers increased headless median time by 0.036 ms. Keep the current clocks, fruit lifetimes and spawn limits.
- **A paid upgrade can write the same state twice.** A single large-fixture save took about 4 ms. First scene loads also block for over a second each on this PC.

## Measurement conditions

Windows, Intel Core i5-8500, Intel UHD Graphics 630, Godot editor executable running the project outside the editor. Graphics runs used Forward+ / D3D12, 1920 × 1080, a window positioned off the desktop, VSync disabled and dummy audio. No release export was measured. The **16.67 ms** comparison line assumes 60 Hz. No specific frame budget was supplied.

External `SceneTree` probes loaded the checked-out scenes without editing them. Saves were disabled before tree entry or used private temporary files. Menu probes set `save_path` before entry. The checkout was already imported. The initial audit changed no game code. The implementation added regression coverage without changing assets, project settings or dependencies.

- Frame time is wall time between successive `process_frame` signals measured with `Time.get_ticks_usec()`. It includes engine work, scheduling and waits. Percentiles are per sample window. Lower is better.
- Fixed-step runs used `--fixed-fps 60` and verified one physics step per sample. This controls simulation time. The resulting wall times do not predict displayed FPS. Headless runs omit actual GPU rendering.
- GPU times are Godot root viewport measurements. Draw counts come from `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`. Neither covers all work between frames. Do not add CPU and GPU medians or assign the gap to one subsystem.
- The gameplay fixtures use Harvest Fair, unmodified starting storage and no manual collection. Workers can run out of room. Early samples include movement and pickup. Later samples include rejected searches, wildlife and waiting. The 24-robot case is a synthetic stress test.

## Baselines

### Rendered gameplay

One fixed-step pass per row after 420 warm-up frames, then 360 sampled frames. The menu row measures steady animation with game resources already loaded. All times are milliseconds.

| Trees / Rivets | Camera | Median | p95 | p99 | Frames over 16.67 ms | Median GPU | Median draws |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Menu | Fixed | 6.14 | 7.46 | 8.45 | 0 / 360 | 3.09 | 189 |
| 3 / 2 basic | Middle | 4.66 | 6.02 | 6.53 | 0 / 360 | 2.29 | 232 |
| 11 / 8 mixed | Middle | 23.06 | 31.05 | 33.58 | 312 / 360 | 6.15 | 650 |
| 11 / 24 basic | Middle | 16.81 | 25.49 | 27.51 | 184 / 360 | 4.70 | 425 |
| 11 / 24 mixed | Middle | 52.18 | 64.87 | 67.42 | 360 / 360 | 9.66 | 1,080 |
| 11 / 24 mixed | Right | 49.79 | 64.13 | 68.98 | 360 / 360 | 4.18 | 59 |

The last two runs ended with the same 51 fruits and 20 working or targeting robots. Visible head bounds fell from 18 to zero. Median draws fell 95%, yet median wall time fell only 4.6%. GPU work decreased substantially. The remaining cost needs investigation on the CPU and rendering submission paths.

### Real-time check and physics catch-up

A second pass removed `--fixed-fps`. It warmed up for at least 420 physics ticks and measured at least 360 more, with the same scene setup. Actual frame counts vary because the engine can run multiple physics steps between rendered frames.

| Trees / Rivets | Median ms | p95 ms | Over 16.67 ms / frames | Physics ticks |
| --- | ---: | ---: | ---: | ---: |
| 3 / 2 basic | 4.05 | 7.38 | 0 / 1,406 | 360 |
| 11 / 2 basic | 4.10 | 6.95 | 0 / 1,410 | 360 |
| 11 / 8 basic | 5.15 | 11.45 | 0 / 1,073 | 360 |
| 11 / 8 mixed | 24.23 | 73.82 | 170 / 213 | 366 |
| 11 / 24 mixed | 228.73 | 367.20 | 45 / 45 | 360 |
| 11 / 24 mixed, right | 230.22 | 280.70 | 45 / 45 | 360 |

**The fixed-step run understates overload.** In another fresh process, the 24 mixed rigs again ran 360 physics ticks in 45 rendered frames. Body and foreground each emitted **8,640 draw signals**, or 192 per frame per layer. At one rebuild per robot per rendered frame each would have emitted 1,080. The extra work can compound a slow frame. Actual savings depend on how expensive each redraw is.

The short stress sample makes the tail percentiles approximate. Eight mixed robots also varied considerably, with a 31.54 ms median in a separate run of the standalone probe below. Use repeated measurements before accepting any change.

### Headless scaling

Three fresh processes. Each row reports the median of three per-run statistics after 1,200 warm-up frames and 1,800 measured frames per run. No file writes in this table. Counts are end-of-window snapshots including the root and debug UI. An empty scene measured 0.006 ms median.

| Trees / Rivets | Median ms | p95 ms | p99 ms | Nodes | Active / fallen fruit |
| --- | ---: | ---: | ---: | ---: | ---: |
| 3 / 2 basic | 0.349 | 0.568 | 0.756 | 841 | 31 / 19 |
| 11 / 2 basic | 0.385 | 0.667 | 0.960 | 1,203 | 113 / 72 |
| 11 / 8 basic | 0.900 | 1.510 | 2.181 | 1,556 | 130 / 80 |
| 11 / 24 basic | 2.336 | 3.742 | 8.308 | 2,361 | 125 / 79 |
| 11 / 24 mixed | 4.580 | 6.835 | 7.736 | 2,662 | 126 / 83 |
| 11 / 24 mixed, right | 4.278 | 6.524 | 7.343 | 2,662 | 126 / 83 |

The headless and rendered windows cover different moments. Compare rows within each table. In particular, the headless workers had no active targets at the end of the sample.

## Findings and proposed changes

These sections describe the original code at `2da32ef`. For the implemented changes and follow-up measurements, see the [first pass](#first-pass) and [second pass](#second-pass).

### 1. Rivet artwork keeps rebuilding drawing commands

**High severity · confirmed sustained cost · medium complexity · high visual risk**

[Artwork](../scripts/RivetArtwork.gd) requests body and foreground redraws every physics tick. `_pose_tool()` requests a claw or clamp redraw even when only its transform changes. [GearArt](../scripts/assembly/GearArt.gd) checks tree visibility, which stays true beyond the camera. It rebuilds the vacuum hose, coils or cylinders every visible-tree process tick. The hose constructs a curve and polygons, the coil draws multiple layers and track motion rebuilds 30 links.

[RivetHead](../scripts/robots/RivetHead.gd) already advances time while avoiding off-camera pose updates. [GroundArms](../scripts/robots/GroundArms.gd) shares animation clips and [DomeMechanism](../scripts/robots/DomeMechanism.gd) retains parts and uses the shared 336-frame wheel.

**Isolation test.** Eight stationary Rivet scenes, same head sequence, no game or valid work callbacks, 60 warm-up and 120 measured D3D12 frames per view. Median wall times in ms.

| Equipment on all eight | In view | Out of view | In-view median draws |
| --- | ---: | ---: | ---: |
| Ground claws | 5.52 | 5.17 | 389 |
| Tree claw and bucket | 7.95 | 8.22 | 333 |
| Shaker, bucket, twin engine | 17.63 | 13.37 | 685 |
| Vacuum, experimental engine, tracks | 26.75 | 18.35 | 1,365 |

Off-camera viewport draw calls were zero for each isolated group. In a separate headless run with 24 off-camera vacuum rigs, the body, foreground, vacuum and engine each emitted **7,200 draw signals in 300 frames**. These are CPU callbacks, distinct from GPU draw calls. The head emitted zero. Even the basic rig emitted 7,200 foreground signals without a bucket or pickup. These comparisons isolate equipment groups. The [second pass](#second-pass) separates the vacuum, engine and body costs.

**Proposed sequence**

1. Mark changed artwork during physics. Request a redraw once per rendered frame using the final pose. Check newly equipped parts and paused previews explicitly.
2. Position tools every tick, rebuilding their local geometry when grip or appearance changes. Update the foreground for bucket, leaf or glint changes, including one clear when an effect ends.
3. Test suppressing off-camera requests with bounds covering the extended tool, held fruit, bucket and effects. Rebuild on re-entry. If visible cost remains high, measure individual attachments before retaining static pieces.

Keep animation clocks, steam timing, physics tweens, random draws, pickup contact and vacuum `mouth` coordinates advancing at their existing cadence. Disabling the entire rig could change collection timing and vacuum reach.

### 2. Simultaneous target searches rescan the orchard and crew

**High severity at larger crew sizes · confirmed spikes · medium complexity · high gameplay risk**

[Rivet](../scripts/Rivet.gd) retries unsuccessful ground searches every 0.4 s and canopy searches every 0.25 s. Assignment changes and completed work can reset the delay. [Movement](../scripts/robots/RivetMovement.gd) is a direct horizontal step. There is no navigation graph to optimize.

[Game._find_robot_fruit](../scripts/Game.gd) requests a filtered array from each [Tree](../scripts/Tree.gd), tests ground state again, checks the zone, variety and available room, then scans other helpers for each eligible fruit. With R robots, F active fruits, B storage slots and S simultaneous seekers, a loose worst-case bound is `O(S × (trees + F × (B + R)))`. B is capped at nine barrels. [GatherTask](../scripts/robots/GatherTask.gd) also searches during vacuum sweeps. [PickingTask](../scripts/robots/PickingTask.gd) uses sorted patrol order and has a distinct whole-tree reservation for shakers.

A separate 30-second headless trace wrapped the existing ground finder, forwarded every call and enabled temporary saves. With 11 trees and eight basic robots, the busiest search frame spent 3.19 ms in seven searches. With 24 basic robots, 1,564 calls occurred across 553 of 1,800 frames. In the worst frame, 24 searches took 14.47 of 21.05 ms with 84 fallen fruit and no save. Free harvest reached 20.94 ms in 18 searches in a 24.90 ms frame.

**Controlled stress test.** With 11 trees, eight grounded and three growing fruits per tree, reset all targets and assign each result immediately in helper order. Median ms for a complete batch over 41 repetitions. The crew column times one separate `refresh()` over 61 repetitions with unclaimed fruit.

| Helpers | Free harvest | Follow order | Full storage | Crew refresh |
| ---: | ---: | ---: | ---: | ---: |
| 2 | 0.86 | 0.64 | 0.73 | 0.14 |
| 8 | 5.48 | 3.12 | 2.86 | 0.44 |
| 24 | 30.92 | 14.54 | 8.84 | 1.43 |

**Proposed first pass.** Iterate `active_fruits` directly in the ground finder. Reject excluded trees early and compute capacity at most once per variety within one synchronous search. Skip reservations when distance cannot beat the current best. Preserve traversal order and strict distance ties. If still expensive, build a local view of current ground claims once per search, respecting task semantics and excluding self. Keep live checks at contact and after awaits. Do not cache across robot turns, stagger decisions, alter retry intervals or use canopy distance to exclude displaced cargo. One pass of filtering 11 populated trees took about 0.05 ms. Array removal alone is unlikely to address the larger spikes.

[OrchardCrew.refresh](../scripts/OrchardCrew.gd) already runs on a 0.3 s timer and explicit events. It recomputes `underway` for task selection and the HUD, tests growth and room repeatedly, and touches each badge and tooltip. If still material, reuse totals **within a refresh** and update text and layout on changes. Preserve hover, pinned varieties, fallback batches, work zones and capability balancing.

### 3. Paid upgrades can cause two synchronous checkpoints

**Medium severity · confirmed duplicate work · low to medium complexity · high persistence risk**

[Game.request_save](../scripts/Game.gd) coalesces deferred requests and schedules an eight-second autosave. A paid [RobotGear.toggle](../scripts/assembly/RobotGear.gd) deducts gold, which queues a checkpoint. Then `inventory.changed` calls [WorkshopProgress.save](../scripts/assembly/WorkshopProgress.gd) immediately. Counting calls to the real snapshot callback during a tracks purchase gave one immediately and two after the deferred queue drained in all three fixtures. The inventory signal had the two expected listeners for persistence and bench refresh. The two writes come from overlapping save paths.

| Trees / crew / fruit | Config bytes | Snapshot | Full save p50 / p95 | Menu probe | Read / restore data | Warm game entry |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 3 / 2 / 33 | 5,313 | 0.13 | 2.82 / 3.23 | 0.82 | 0.85 | 47.16 |
| 11 / 8 / 121 | 16,043 | 0.34 | 3.89 / 4.37 | 1.41 | 1.41 | 69.92 |
| 11 / 24 / 121 | 18,627 | 0.41 | 4.02 / 4.95 | 1.57 | 1.60 | 105.65 |

Times in ms, headless medians unless indicated. Same fruit mix per tree as the search fixture. Snapshot used 61 calls, save/probe/read 41 each. Full save includes [OrchardSave.snapshot](../scripts/OrchardSave.gd), ConfigFile serialization, temporary write and rename. Warm entry is 12 trials of instantiation through `add_child` with the private save after purchase and the PackedScene cached. It includes restore, building UI and reconstructing the world. Columns overlap.

**Recommendation.** Let a successful immediate save satisfy an already pending request for the same state. A later change must still schedule a write. Preserve synchronous pause, quit and close handling, atomic replacement, write failures, version checks, legacy migration and stable crew IDs. Verify the reward claim path too. [RobotCustomizer._renamed](../scripts/assembly/RobotCustomizer.gd) can request a save per text edit on different frames. Measure typing before changing its durability.

### 4. First scene loads stall transitions

**Medium severity · confirmed loading cost · medium complexity · medium risk**

Three fresh D3D12 processes loaded splash, then menu, then game, keeping earlier resources referenced. Median first resource load was **1.175 s for the menu** (1.168–1.300 s) and **1.594 s for the game** (1.583–1.687 s). Game load, instantiation and fresh tree entry together took 1.655 s median. The probe separated stages and excluded fades, startup, disk-cache eviction and first presentation. The operating system may have cached files.

[StudioSplash._menu](../scripts/StudioSplash.gd) changes scene at the end of the logo or on skip. [MainMenu._start](../scripts/MainMenu.gd) loads the game synchronously after fading. The menu reads Continue availability, validates again on click and the game reads on restore. The measured probe cost is small next to scene loading.

**Recommendation.** If transition latency matters after the runtime work, test Godot's built-in threaded resource loading for the next scene during the existing splash or menu. Instantiate on the main thread after the existing guards. Measure peak memory, idle menu cost, skip, fast double-clicks, cancellation, errors and time to first playable frame. Do not start a farm behind the menu or extend the logo to hide work.

### 5. Hidden workshop and per-robot UI

**Low to medium severity · confirmed extra work, savings unmeasured · low to medium complexity · medium risk**

- [AssemblyBench](../scripts/assembly/AssemblyBench.gd) builds 238 nodes including hidden customization UI at setup, counting non-internal nodes recursively. [Blueprint.show_robot](../scripts/assembly/Blueprint.gd) instantiates a full Rivet. Its hidden customizer artwork clock advanced 2.0 s in 120 physics ticks after dismissal. The preview has no work callback. Hiding the bench leaves child animation active under the always-processing panel.
- A registered basic [Rivet scene](../scenes/Rivet.tscn) counted 50 non-internal nodes, including nine for [RobotFruitPicker](../scripts/RobotFruitPicker.gd). Every registered robot routes clicks to the shared crew panel, but still builds the fallback popup and three choices. That is 216 popup nodes with 24 helpers. First measure their setup cost. Retain the standalone selection path.
- After one open, customize and dismiss sequence, 51 more customize/cycle/dismiss repetitions kept inventory listeners at two and reported zero orphan nodes. Total nodes went from 861 to 870 as active fruit rose from one to four, matching three nodes per fruit. No evidence here warrants a preview pool.

**Recommendation.** Suspend hidden preview subtrees and restore their process mode on show, preserving paused-menu animation and reopening behavior. Consider lazy creation of fallback choices and rarely used tabs if startup profiles justify it. Keep bench and inventory updates event-driven.

## Coverage and lower-priority risks

The review followed `project.godot` through the launch scenes and checked all 65 runtime scripts, 27 scenes, three text resources, 14 shaders and 62 import sidecars. Static inventory covered the 11 regression scripts and the offline wheel baker. Source counts describe scope only.

| Area | Evidence and disposition |
| --- | --- |
| Frame callbacks | 14 `_process` and five `_physics_process` definitions. Instance counts matter more than definition counts. [WorldCamera](../scripts/WorldCamera.gd) polls input and reapplies center. [SaplingShop](../scripts/SaplingShop.gd) limits preview work to active modes. [Fertilizer](../scripts/Fertilizer.gd) disables processing when idle. [OrderScroll](../scripts/OrderScroll.gd) enables continuous shine only for special orders. No measured case for a global update manager. |
| Growth and fruit | [Game.tscn](../scenes/Game.tscn), [PlumTree](../scenes/PlumTree.tscn) and [PearTree](../scenes/PearTree.tscn) override the script limit of five to 100. [Tree.tscn](../scenes/Tree.tscn) has nine spawn markers and 1–3 s intervals. Planted trees copy the effective limit. Fallen fruit releases a marker before leaving the active array. Cargo drops have a separate spawn path. [Fruit](../scripts/Fruit.gd) uses tweens, timers and signals, with no per-fruit process callback. Preserve the 30 s sapling, Sunburst and fertilizer clocks, rotten eligibility, collisions and saved stage timing. No demonstrated need for pooling or reduced production. |
| Wildlife and station | [Pig](../scripts/Pig.gd) polls for targets when needed, [Hedgehog](../scripts/Hedgehog.gd) uses area contact, and [FoxRig](../scripts/FoxRig.gd) caches meshes. [FoxDen](../scripts/FoxDen.gd), the sleeping pig and [PipArtwork](../scripts/PipArtwork.gd) retain off-camera visual work. [Pip](../scripts/Pip.gd) uses signal-fed queues and an idle check. [Still](../scripts/Still.gd) uses timers and bounded slots. [CrystalTank](../scripts/CrystalTank.gd) redraws while visible. The [second pass](#second-pass) measured and reduced the off-camera work. |
| Resources and rendering | 57 imported images including the icon, 23 with mipmaps, plus five WAV files. All image sidecars use compression mode 0 with no size limit. The gameplay reference graph reaches 47 image files. The shared 2048 × 1344 [clockwork sheet](../assets/clockwork_wheel.png) is about 14 MiB at RGBA8 with mips. The 1163 × 1353 plum and pear each model at about 6 MiB despite small world sprites. Review full UI usage and atlas coordinates before considering any import change. |
| Memory | In the fixed graphics pass, Godot reported 328.2 MiB texture memory at starter sample end and 328.4 MiB with 24 mixed robots. Total video memory rose from 411.1 to 688.6 MiB. These are engine counters on integrated graphics. Textures are shared and total video allocations fluctuate. The real-time middle view with 24 mixed robots ended at 1,226 MiB total video memory. At the end of that run after scene teardown, it was 385 MiB with game resources still loaded. Track this separately from texture size. |
| Shaders and packaging | [Orchard path](../assets/orchard_path.gdshader) samples three strips and repeats the blend for the lower band. No shader-specific bottleneck was established. Eight PNGs, two shaders and one WAV lacked a path from the launch graph in the static scan. Unreferenced source files do not imply runtime residency. Verify export filters and dynamic references before any cleanup. |

**Lifecycle check.** A headless five-minute simulation with 11 trees, eight mixed robots and a private save sampled every 30 simulated seconds. Active fruit ranged from 122 to 142, total nodes from 1,625 to 1,703 and Godot static memory from 365.3 to 366.6 MiB. No orphans were reported in those ten samples. After teardown only the scene-tree root remained. The compact probe initially reported outstanding WAV playback objects on immediate exit. Allowing audio to drain after timing cleared the warning on both headless and graphics reruns. This short check cannot rule out long-session leaks. A longer session can accumulate unclaimed drops or den rewards by design.

## Prioritized roadmap

| Order | Original scope | Expected impact | Verification gate |
| --- | --- | --- | --- |
| 1 | Coalesce repeated physics redraws per rendered frame, skip unchanged tool and foreground geometry, then test off-camera suppression. Measure each step independently. | Largest opportunity for steady frame time, especially with upgraded rigs. | Fewer idle and off-camera draw signals. Improve rendered p95 for eight mixed helpers. Preserve poses, contacts and effects. |
| 2 | Reduce repeated ground eligibility and reservation checks. Revisit crew totals only if needed. | Lower p99 and fewer simultaneous-search spikes. | Same target and routing decisions. Reduce the populated search batch and traced worst search time. |
| 3 | Coalesce redundant successful checkpoints. | One fewer full write on a paid upgrade. | One write for one purchase. Preserve later edits, failures, pause and quit. |
| 4 | Suspend inactive previews, then evaluate lazy UI and transition loading separately. | Reduce hidden work, entry time and loading stalls. | Compare first and repeat opens, transition time and peak memory. No background play. |
| 5 | Investigate texture residency, transient buffers and remaining animation or wildlife work only if measurements warrant it. | Possible memory or rendering gains, currently unquantified. | Require a repeatable bottleneck and visually equivalent frames before changing imports or rendering. |

The [first pass](#first-pass) covered steps 1 through 4. The [second pass](#second-pass) investigated step 5 and implemented the measured rendering, wildlife and nickname improvements. The texture measurements did not justify import changes.

## Verification strategy

All 11 existing test scripts returned exit code 0 with their success messages and no script errors under Godot 4.7.1. The full suite passed again after implementation. Use the [test map](ARCHITECTURE.md#verification) for future changes.

| Concern | Regression checks |
| --- | --- |
| Rig timing and visuals | `RobotSwivelTest`, `ExperimentalEngineTest`, `RobotGearTest`, `ModularRivetTest`. Add draw counters during catch-up and a pan away and back during reaching, holding, bursting and idle. Compare frames at matching simulation ticks for both facings, camera edges, foreground clears, eyes, steam, shoulder mounts and tool contact. Include the menu, paused bench and crew portrait. |
| Work and fruit | `CoordinationTest`, `OrchardTest`, `FoxTest`, `PigTest`, `CrystalTankTest`. Match selected target identities and order, equal distances, simultaneous claims, shakers, tool swaps, zones, sale, special routing, full storage, rotten fruit and displaced drops. Compare pickups, yields and saved states over a fixed input sequence. |
| Saves and UI | `StartupTest`, `WorkshopTest`, `ModularRivetTest`, `OrchardTest`, `RobotGearTest`. Count captures and completed writes on private files, including a purchase followed by another edit in the same frame. Exercise failed writes, quit, restore, nickname edits, assembly, migration and repeated open/close cycles. |

For comparisons run at least three alternating before/after trials on the same machine. Record median, p95, p99, frames above budget, physics ticks per frame, draw callbacks, viewport GPU time, draw calls, nodes, orphans, texture and total video memory. Hold camera, equipment, display flags and scenario order constant. Compare against run-to-run variation. Reject changes that alter gameplay or the rendered appearance. Check the target release export at normal window settings before declaring a frame-rate target met. Include upgraded storage and repeated save/load cycles in future soaks.

### Reproduction

The fixtures bypass progression only to set up the test. The extra tree positions pass `planting_error`, and the helpers use the normal registration path. Basic robots use the default head and ground claws. Mixed robots cycle through all seven heads and four equipment sets in the order below. The world seed is 377. Idle gestures use an independent randomized generator, so pose timing can vary. Keep the player's save isolated in all future probes.

<details>
<summary>Standalone timing probe for the main gameplay tables</summary>

This compact version reproduces the gameplay workload and principal counters. The audit also used separate probes for stage timings, draw signals, search calls, saves and resource counts. Save the snippet outside the repository as `OrchardProbe.gd` in the temporary directory. These PowerShell examples assume the repository root and a `godot` command pointing to Godot 4.7.

```powershell
$probe = Join-Path $env:TEMP "OrchardProbe.gd"
godot --headless --path . --fixed-fps 60 --script $probe -- 11 8 basic 960 headless
godot --path . --windowed --resolution 1920x1080 --disable-vsync --audio-driver Dummy --fixed-fps 60 --script $probe -- 11 24 mixed 2880 fixed
godot --path . --windowed --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script $probe -- 11 8 mixed 960 live
godot --path . --windowed --resolution 1920x1080 --disable-vsync --audio-driver Dummy --fixed-fps 60 --script $probe -- 11 24 mixed 960 pan
```

Use 960 for the middle camera, 2880 for the right. The recorded graphics runs also used `--position 28000,28000` for an unobtrusive window. The examples omit this flag to allow visual inspection.

```gdscript
extends SceneTree

func _initialize():
    run.call_deferred()

func run():
    # User arguments are tree count (3 or 11), crew, kit, camera X and clock.
    var a = OS.get_cmdline_user_args()
    var scene = load("res://scenes/Game.tscn")
    seed(377)
    var game = scene.instantiate()
    game.workshop.path = ""
    root.add_child(game)
    game.order_picker._choose(game.order_picker.cards[2])
    game._camera.pan_to(960)
    var xs = [-750, -475, 2110, 2380, 2650, 2920, 3190, 3460]
    if int(a[0]) == 11:
        game.gold = 100
        for i in xs.size():
            assert(game.planting_error(xs[i]).is_empty())
            game._add_tree([&"apple", &"plum", &"pear"][i % 3], xs[i], false, &"")
    for i in int(a[1]) - 2:
        game._spawn_helper("rivet")
    game.workshop.assembly.built["rivet"] = int(a[1]) - 2
    if a[2] == "mixed":
        var heads = ["classic", "clockwork", "signal", "tesla", "steam", "beacon", "vane"]
        var kits = [[], ["claw", "bucket"], ["shaker", "bucket", "twin"],
            ["vacuum", "experimental", "tracks"]]
        for i in game._helpers.size():
            var robot = game._helpers[i]
            var profile = game.crew.gear.profile(robot)
            profile.head = heads[i % 7]
            profile.parts = kits[i % 4].duplicate()
            game.crew.gear.apply_to(robot)
    game.crew.refresh()
    if int(a[3]) != 960:
        game._camera.pan_to(int(a[3]))
    if a[4] == "pan":
        for i in 3:
            assert(game.still.upgrade_tank())
        game.fox_den.lanterns = 3
        game.fox_den.deposit("gold")
    var warm = 1200 if a[4] == "headless" else 420
    var length = 1800 if a[4] == "headless" else 360
    if a[4] == "pan":
        length = 600
    var start = Engine.get_physics_frames()
    while Engine.get_physics_frames() - start < warm:
        await process_frame
    var frames = []
    var draws = []
    start = Engine.get_physics_frames()
    var last = Time.get_ticks_usec()
    while Engine.get_physics_frames() - start < length:
        if a[4] == "pan":
            var phase = TAU * (Engine.get_physics_frames() - start) / length
            game._camera.pan_to(960 + 1920 * sin(phase))
        await process_frame
        var now = Time.get_ticks_usec()
        frames.append((now - last) / 1000.0)
        last = now
        draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
    frames.sort()
    draws.sort()
    var n = frames.size()
    print("frames, ticks, median/p95/p99 ms, median draws ", [n,
        Engine.get_physics_frames() - start, frames[(n-1)/2],
        frames[ceili(n*0.95)-1], frames[ceili(n*0.99)-1], draws[(n-1)/2]])
    print("Frames over 16.67 ms ", frames.filter(func(ms): return ms > 16.667).size())
    game.queue_free()
    # Let queued frees and outstanding audio playbacks drain after timing.
    for i in 6:
        await process_frame
        OS.delay_msec(25)
    quit()
```

</details>
