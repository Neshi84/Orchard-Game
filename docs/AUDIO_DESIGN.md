# Orchard sound design

**Recommendation — cozy mechanical workshop.** Give the player three sounds they can recognize with their eyes shut. A sprung brass click means Rivet got the fruit. A hollow wooden double knock means the hopper accepted it. Glass settling into wood means a bottle entered inventory. Only the twelfth bottle gets the extra latch. Leave enough quiet between actions to hear the trees.

**Implemented 30 December 2026.** This file records the audit of `e6fd52d`, the listening study and the live workshop mix. Game and the preview now share the same playback code. The five original WAVs and version 6 orchard saves are intact. No new runtime dependency or music was added.

Use **Settings** from the title screen or **Esc → Sound** from the orchard. All sounds, Orchard, Robots, Machinery and Menus start at 100% of their designed balance. Drag a slider and release to hear one sample. Zero silences a group. Mute all keeps the levels. Reset levels restores the original balance. For a calmer orchard try Machinery at 60% and Robots at 80%.

## Listen first

Open [AudioPreview.tscn](../tools/AudioPreview.tscn) and press **F6**. Listen at the same system volume for both passes. Press **B** to restart with the four original production sounds, **R** to restart with the workshop mix. Close any paused panel first. Pan with A/D or the arrows to check distance. The preview instantiates the actual Game with an empty workshop path before tree entry. It uses default levels and leaves both the player's orchard and sound settings alone. Use the preview scene for this exercise, as running Game directly can autosave.

| Approximate time | Look and listen for |
| --- | --- |
| 0–3 s | Wind and one bird in the canopy. Rivet closes the tree claw on the left. The blue hopper lamp answers after the stow motion. |
| 3–5 s | Fruit arcs into the barrel. The softer wood sound lands at the rim. The first fill starts at the nozzle on the right. |
| 5–8 s | The second fill overlaps the arm taking the first bottle. The fingers open and the glass settles behind the board at 11/12. |
| 9–13 s | The next release turns the counter green. The preview follows the forklift as the warehouse opens on the right. The motor starts when the shutter clears. |
| 13–19 s | Forks engage, the loaded mast rises, the motor reverses and a replacement crate settles. The truck backs into the warehouse and the shutter closes. |

The preview supplies one ripe apple and two bottles already in the queue, starting at 10/12. These are independent jobs. Rivet has **no delivery trip**. A pick and a successful stock receipt have different meanings. The barrel receives the apple later. The forklift never credits or spends bottles. No clock, saved field or production delay depends on an audio clip.

## Three directions

| Direction | Signature and strength | Weakness | Fit |
| --- | --- | --- | --- |
| **Cozy mechanical workshop** | Wood, short brass springs, glass and air. Materials match the painted bench and the gripper shared by Rivet and the arm. Contacts explain the line. | Hard transients can merge as the orchard fills. Limit simultaneous impacts and keep drives behind the contacts. | **Best fit now.** The bottle landing and the final latch are intelligible from across the viewport. |
| Playful retro-futuristic robot colony | Each helper has a little vocal gesture. A curious motor inflection or an answering spring can make a pair feel alive. | Repeated chatter is conspicuous, especially with 24 helpers. It can sound like a notification. | Borrow the inflection for rare starts or idle gestures. Revisit if social interaction becomes central. |
| Peaceful nature-focused orchard | Broad wind, moving branches, distant birds and very quiet tools give the garden room to breathe. | Quiet machine state changes are easy to miss behind foliage or on laptop speakers. | Borrow the background for the workshop. A future low-machinery mix could favor this direction. |

**Listening judgment.** In the baseline the barrel impact dominates and both bottles sound the same. The new pause between pluck and receipt makes the direct transfer legible. The full crate has a distinct ending without a fanfare. The first prototype's broad wind covered the smaller contacts, and a sweeping motor pitch made the pour feel electronic. The revised balance puts wind lower, reduces the pitch sweep and uses uneven bubble attacks. The live mix keeps the grip and latch. Both new pours use short bursts of air, changing liquid resonance and a tapered stop in the 600 ms available. The bird phrase and motor are stylized and still need a longer fatigue test.

## Baseline audit at `e6fd52d`

At the audited revision the tracked asset inventory, scene resources, scripted players, project settings, generation tools and history contain five WAVs. There is no music, environmental bed, audio autoload, custom bus layout, user volume control, positional player or shared playback policy. All five routes use ordinary `AudioStreamPlayer` on Master. The Settings page is a placeholder. Menus give visual feedback only. No time-of-day system was found.

The table gives measured PCM **source** levels in dBFS, before the player fader. RMS includes tails and silence. It is useful for spotting mismatches and does not measure perceived loudness.

| File under `assets/audio/` | Format and length | Peak / RMS | Original event and gain | Recommendation |
| --- | --- | --- | --- | --- |
| `fruit_barrel_hit.wav` | Stereo 44.1 kHz, 1.314 s | −2.4 / −22.3 | Barrel accepts fruit, −9 dB, up to two voices per barrel | Keep the heavy body for a lid or full load. Use a lighter hit for one fruit. The hit starts on acceptance, ahead of the visible 0.38 s toss. |
| `liquid_pour.wav` | Stereo 44.1 kHz, 2.833 s | −12.5 / −37.0 | Still shows the stream at −7 dB and stops playback when the tween finishes | Keep as a candidate. The current 0.60 s fill cuts through flowing water. Audition two short edits with a shaped end once provenance is confirmed. |
| `bottle_clink.wav` | Mono 24 kHz, 0.460 s | −2.4 / −21.2 | Still collects a bottle, −10 dB, including manual and conveyor collection | Keep for deliberate manual collection. Separate automatic placement from that brighter pickup. Avoid doubling the arm release. |
| `barrel_tumble.wav` | Mono 24 kHz, 0.340 s | −1.8 / −19.9 | PackingDock creates a player, −19 dB, 1.4× pitch, at the **start** of the crate exchange | Keep as a small wood layer. Compare it with the preview's lower, later settle at dock availability. |
| `pig_squeal.wav` | Mono 44.1 kHz, 0.612 s | −4.3 / −13.0 | Clicking a visiting pig, −8 dB with 0.94–1.06× pitch | Preserve the character. Test a quieter trim by ear against a purchase and a pick. This has the highest source RMS. |

The checked-out `Game.tscn` enables the packing arm, while the standalone station defaults to the original conveyor. A fresh game starts without that purchase. The current setup reuses player nodes, which is worth keeping. However the three starter barrels can already request six impact voices between them. Level four can route two fruit in a tick. Off-camera receivers play at full gain and there is no global cap. Those are overlap risks. The measured baseline did not clip. No existing evidence establishes an audio CPU bottleneck.

## Cue inventory and ownership

The following sounds run in the orchard. Each audible event comes from the object that knows the outcome. Changes to stock, timers, order handling, movement and save data remain independent of playback.

| Trigger | Listening cue | Source or rule |
| --- | --- | --- |
| Rivet extends the tree claw | A sleeve slides against three pawls | `extending` after the 260 ms pressure rise. `reach` follows the rig's speed. |
| Successful tree pluck or ground pick | Spring, stem break, small retracting gears | `pluck1/2` after a successful pick or accepted ground collection. No click for a missed target. |
| Trunk shake or vacuum sweep | Rough wood rattle or soft intake | `shake` at the actual rattle, `sweep` on a successful pickup. Group multi-catches. |
| Hopper accepts a pickup | Wood and a smaller rebound at the blue lamp | `received` plays `drop1/2`. Reservations and refusals stay quiet. There is no extra trip. |
| Hopper transfer and barrel arrival | Gate pawl followed by a deeper knock | `transferred` plays `gate`. The 380 ms toss ends with `landed` at the rim. `wood` reuses the second drop at lower pitch. A direct deposit sounds immediately. |
| Barrel empties, machine starts and stops | Lid knock, intake and a soft release | `lid` on emptying, `start` on first new active batch, `stop` on last heating timer ending. Saved batches resume without another startup. |
| Fill stream appears | A rising burble and valve closing | `fill1/2` alternate, timed to the fill tween. Seek into the sound on restore. Skip a remaining tail of 25 ms or less. |
| Conveyor motion and arm grip | Roller chatter, closing fingers and a short loaded motor | `belt` on actual motion, `grip` when the arm takes the bottle. A blocked belt doesn't keep making noise. |
| Arm release | Glass and wood settle about 90 ms after release | `seat1/2` or `full` with an extra latch at 12. A restored full crate calls its truck without another latch. |
| Manual pickup or original conveyor | Brighter pickup click | Existing `bottle_clink.wav` at −12 dB, suppressed for arm placements. |
| Truck dispatch, engagement and dock exchange | Tread travels across the stereo field, forks lock and the motor reverses | `approach` follows the truck. `lift` starts on crate reparenting with 120 ms to lift, 560 ms up and a 160 ms hold. `wood` marks the replacement crate becoming available. |
| Canopy and wildlife | Wind with independent rustling in each ear, occasional bird or insect | One stereo `grove` bed. `bird` or `cicada` starts after 3–7 s, then every 13–33 s at varying visible positions. The listening scene schedules two bird calls. The visiting pig retains its own positional squeal at −13 dB on Ambience. |

### Robot personality

| Helper | Motion and character |
| --- | --- |
| Rivet | A padded step for legs, linked chatter for tracks, rubber roll for wheels. A gesture may trigger a sleepy release or a brief mechanical greeting. |
| Bee | A short flutter on takeoff. Footsteps drop out while airborne. |
| Racer | A faster tire sound at 1.28× speed before small pitch variations. |
| Mossy | Uneven suspension creaks, at least 1.6 seconds apart. |
| Forklift | Lower, wider tread with a short glass rattle under the effort of lifting. |

The robot emits travel events every 72 world units. One shared movement interval of 340 ms keeps a crew from sounding like a marching band. Idle responses start after at least seven seconds with a shared 13–27 s rest between accepted gestures. Assembly uses a spring winding up on unlock. Napping uses a slowing release. There is no general power switch or simulated shutdown on load, despawn or skin preview. The contact itself marks ordinary task completion.

### Interface and rewards

| Interaction | Response |
| --- | --- |
| Button, open, back, inventory | A wooden press, parchment open/close or one shelf sound for the whole inventory. Hover, cell refresh, focus and totals stay quiet. |
| Purchase, customization and unlock | Coin into a tray, socket lock for fitting, storage or cosmetic changes, longer spring for a new robot or workshop request. |
| Regular and special orders | A stamp on shipping. A longer latch and bright glass decay on successful special claim, after stock deduction. |
| Notification and rejection | A flick when new stock enables an order. A muted double knock for rejected actions such as insufficient funds. |
| Saving | A brief closure after a successful Save & quit. Failure keeps the menu open with a warning and blocked key. Automatic checkpoints, pause-open saves and nickname writes stay quiet. |

## Architecture and mixing decisions

[WorkshopMix.gd](../scripts/audio/WorkshopMix.gd) is a normal Game child. It binds the hopper, helpers, production station and dynamically installed packing line. [AudioPreview.gd](../tools/AudioPreview.gd) uses that same mixer or reconstructs the original four playback routes locally for comparison. The baseline pass still uses today's Master limiter. No per-robot audio node, global event bus or runtime sample generation is required.

| Concern | Implementation |
| --- | --- |
| Routing | [Default layout](../default_bus_layout.tres) sends Ambience, Robots, Machinery, UI and the reserved Music bus to Master. The Master hard limiter has a −1.5 dB ceiling. There is no empty music slider. |
| World | Six pooled mono `AudioStreamPlayer2D` voices and one stereo `AudioStreamPlayer` bed. The existing pig player is separate. The pool rejects new requests beyond the visible canvas plus 96 pixels, before reserving a voice or cooldown. Range 1,410, attenuation 0.31 and panning strength 0.58 at the current zoom. Only active followers need position updates. |
| Priority | Background cues can start below two active voices. Ordinary actions including reach and belt can start below four, pluck, drop and fill below five. Completion, lift and deliberate pickups can use the sixth. Never cut a contact to make space. No more than two matching streams. Total linear world voice gain is capped at 1.6 with 0.17 held back per vacant slot. |
| Variation | Global gaps of 140 ms to 16 s per cue. Alternate takes where available, trim down by up to 1.4 dB and vary pitch ±4% using a private RNG. The arm extension, pour, belt and truck segments retain their timing. Synchronized stations can intentionally share one audible event. |
| Bed and pause | A two-second equal-power overlap is baked into a 16 s forward loop. Fade up over 750 ms. World playback, wildlife timers and the cue clock pause with gameplay. |
| Interface | [InterfaceAudio.gd](../scripts/audio/InterfaceAudio.gd) belongs to the menu or Game. Two non-positional players stay active while paused. Keep the most useful response in a deferred group. Apply 85 ms cooldowns, 350 ms for rejection. Drag-release samples use the selected bus. |
| Preferences | [AudioSettings.gd](../scripts/audio/AudioSettings.gd) shares the menu dialog and theme. Levels map linearly to amplitude. Write `user://audio.cfg` after 300 ms of inactivity or when the dialog closes. Missing values use defaults. Private orchard paths bypass player preferences in tests. No workshop schema change. |

For another production line, call `watch_station` before installing or restoring its conveyor. Bind new helpers through Game's existing registration path. Add cues to the owning table with a bus, trim, gap and timing rule. Keep checks for purchase success, actual contact and stock acceptance with the gameplay object. Recheck the baked offsets whenever the arm, conveyor or truck animation changes.

## Assets, provenance and iteration

All 37 new WAVs in [assets/audio/workshop](../assets/audio/workshop/) are original seeded renders of [bake_audio.py](../tools/bake_audio.py). They contain no imported recordings, music, model output or third-party samples. The script reads no source assets. Preserve it with the files as their source record. No external sample attribution is involved in this set. The five pre-existing files remain unchanged. Only the squeal and manual clink remain in regular play. The other three remain available for comparison. History traces them to `8cdaea2`, `712e43b`, `6170c28` and `23d0ea7`, but the repository does not establish recording rights. Confirm provenance before reusing them in new edits or distributing them.

The baker uses the Python standard library with seed 377. It layers decaying material resonances, filtered friction, irregular tooth strikes, loaded motor harmonics, small reflections, a changing liquid cavity and hundreds of short bubble impulses. A shared low breeze sits under independent leaf textures. One-shots have fixed lengths, shaped endpoints and a common sample ceiling of 0.55. Final balance comes from the cue trims. Sources total 2,733,308 bytes, 24 kHz signed 16-bit PCM. Only the grove is stereo. Its import sidecar selects uncompressed forward looping. Retain the generated sidecars.

**Reproduce from the repo root** using the [local commands](DEVELOPMENT.md#local-commands) to set `$python` and `$env:GODOT_BIN`. The first command overwrites the generated workshop WAVs and is optional for listening.

```powershell
& $python tools/bake_audio.py
& $python tools/check.py --import AudioPreviewTest AudioSettingsTest
& $python tools/assets.py
& $env:GODOT_BIN --path . --log-file "$env:TEMP/orchard-preview.log" res://tools/AudioPreview.tscn
```

For a finite take, append `-- --once` to the scene command. It suppresses preview input, fades the bed after 16.55 s and exits around 18 s. To capture picture and sound, add `--write-movie .godot/workshop.avi --fixed-fps 30` before the scene path. Compare an export at matched listening level. Do not apply the viewing copy's gain to gameplay.

| Candidate workflow | Where it earns its cost |
| --- | --- |
| Seeded renders and original Foley | Keep the precise baked contact timing. Next, record small wooden boxes, tools and pouring water in a quiet room. Layer real friction under the strongest synthetic resonances. |
| Editing and analysis | Audacity would help with listening, cut points and loop inspection. A full FFmpeg build with loudness meters could batch-check exports. Trim excess lead-in while retaining the attack, taper cut tails, compare short-window RMS and peaks, then match by ear in game. Avoid peak-normalizing every sound to full scale. |
| External libraries | Consider verified CC0 or separately licensed material for hard-to-record birds. Keep author, exact source URL, license text, acquisition date, edits and required credit beside each accepted asset. Skip unclear rights. |
| Generated audio services | Audition dry isolated alternate textures if local recordings fall short. Keep generation records and usage terms, review unwanted voices or music, then edit to the actual animation duration. None used here. |

No new tools were installed and no paid services were used. Review cost and get approval before either step.

## Validation and limits

Godot 4.7.1 on Windows. The full run passed 18 standalone tests and 13 GUT tests, including legacy saves, interrupted harvesting, inventory, orders and both conveyor paths. Asset checks verified 125 import paths. All six new GDScript files pass the project linter and formatter. The broader advisory check still reports existing issues in touched legacy scripts.

- [AudioPreviewTest.gd](../tests/AudioPreviewTest.gd) checks the ordered contacts against game state, refusals, timing, stock, pause, camera rejection, replay and the six-voice budget. The sequence test releases voices after dispatch because fixed simulation can outrun audio playback. Saturation is tested separately with six live voices.
- [AudioSettingsTest.gd](../tests/AudioSettingsTest.gd) checks the separate preferences file, reset, mute, bus routing, paused navigation, UI priority, purchase and reward feedback, robot variants and a partially filled bottle. Test scenes set private paths **before** entering the tree. Some tests leave 100 ms after teardown for the audio thread to release the grove.
- Reviewed the rendered startup and pause controls at a 1920×1080 internal resolution, including a 1280×720 window. In the 30 fps walkthrough the extension was at frame 36, pick at 55, receipt at 79, first fill at 139, belt at 156, grip at 187, release at 217, full latch at 273 and fork lock at 366. The real recording exposed competition between bird, footstep, extension and belt. Raising the two tool cues above background priority made both audible.
- The 24.33 s movie with the sound controls peaked at −16.0 dBFS with an RMS of −40.0 dBFS before export gain. The review copy has a uniform **+12 dB** adjustment. The decoded stereo AAC peaked at −4.0 dBFS with zero clipped samples. The pick favors the left, the dock favors the right. This is a sample-peak check. Perceived loudness and device latency vary.
- The 16 s grove crossed the seam without an audible click. At the PCM boundary the left/right steps were 464/77 counts against typical adjacent-sample RMS changes of 1,638/1,596. The grove has no bird baked into its loop.

### Load experiment

Use the preview fixture with claws at one reachable point, a level-four hopper with outlets blocked for counting, and simultaneous extra station nozzles. In fixed-step simulation the high-water mark was five active world effects. The separate real-time headless measurements below used a temporary `AudioEffectRecord` on Master at 44.1 kHz. Each burst admitted one pluck, one receipt and one fill. Quieter voices varied with timing. Every reserved fruit reached the hopper.

| Active Rivets | Concurrent fills | Fruit accepted | Peak simultaneous world effects | Master peak | Master RMS |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 2 | 1 | 2 | 3 | −17.6 dBFS | −37.8 dBFS |
| 8 | 2 | 8 | 3 | −18.5 dBFS | −38.5 dBFS |
| 24 | 4 | 24 | 3 | −19.1 dBFS | −38.3 dBFS |

A separate `tools/OrchardProbe.gd -- 24 mixed pan` run used 11 trees, 1,200 warmup ticks and 600 measured headless ticks. The median was 2.00 ms and p95 was 3.29 ms, with zero frames over 16.67 ms. These timings cover the entire headless simulation on this PC. They cannot isolate audio-thread cost or predict rendered frame rate.

## Priorities after integration

1. **Release check.** Confirm the source rights of the original clink and pig squeal before redistribution. Review the remaining three recordings before shipping the comparison scene. Keep the generated source and import records together.
2. **Listening comfort.** Run quiet, mixed and crowded orchards for at least 20 minutes each on headphones and laptop speakers. Check panning, muted groups, menu transitions and resumed jobs. Watch for repetition of the bird phrase, tire noise and special-order stamp. These extended listening sessions remain open.
3. **Refine only where needed.** If a sound becomes identifiable by repetition, add another original take or lengthen its shared cooldown. If many independent stations are introduced, compare the current shared cooldown with grouping nearby impacts by location. Measure allocations and mix cost in a target export before increasing the pool.
4. **Follow future game states.** Add time-of-day ambience only if the orchard gains a clock. Add distinct boot and shutdown events only when the robots have an explicit power state. Keep those cues out of restoration and portrait creation.
