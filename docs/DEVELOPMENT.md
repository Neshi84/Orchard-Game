# Orchard development

[Commands](#local-commands) · [Benchmarks](#benchmarks) · [Assets](#assets-and-git) · [Codex](#codex-workflow) · [Optional tools](#optional-trials) · [Documentation](#documentation-backlog)

## Audit and priorities

The 27 December 2026 audit covered the working tree at `2da32ef`, including pending performance changes. The installed Windows editor reported `4.7.1.stable.official.a13da4feb`. The project requests Godot 4.7, Forward+, D3D12 on Windows and a 1920 × 1080 canvas. The installed editor was outside PATH.

- The 27 scenes and 65 runtime scripts already separate game composition, crew, tasks, rigs and workshop state. Follow [ownership](ARCHITECTURE.md#entry-points-and-ownership) before changing the 747-line `Game.gd`. No new service layer is needed for testing.
- Eleven standalone SceneTree tests already covered full scenes and saves. They had individual commands, no shared runner or CI job. Local smoke scripts under ignored `.godot/` are disposable. No release export preset was present.
- The existing wheel baker needs graphics. The performance audit included a useful probe as a Markdown snippet. Both can run independently of gameplay code.
- The checkout had contributor guidance but no project Codex configuration, local skills, Godot MCP, GUT addon or lint setup. Loading every guide for every task and maintaining a second suite would add overhead.

| Priority and choice | Benefit | Ongoing cost |
| --- | --- | --- |
| 1 · Godot CLI and [test runner](../tools/check.py) | Repeatable startup, focused and full checks with timeout and log checks | Low. Keep the test naming and completion convention. Recheck the version guard at engine upgrades. |
| 1 · [Contributor guide](../AGENTS.md) and six focused skills | Load the relevant workflow on demand | Low. Update ownership paths when moving code. |
| 2 · [Orchard probe](../tools/OrchardProbe.gd) | Reproduce small, expanded and crowded scenes without hand-editing saves | Medium. It uses internal scene methods. Recheck fixtures after changing world placement, kits or startup. |
| 2 · [Python asset checks](../tools/assets.py) and existing [wheel baker](../tools/BakeClockwork.gd) | Detect sheet drift, map uniform frames and preserve the original lighting | Low. Maintain the sprite dimension checks and visually review rebakes. |
| 2 · EditorConfig and Git attributes | Match existing indentation and protect binary assets from text conversion | Low. Classify new source formats as they appear. |
| 2 · [GUT 9.7.1](https://github.com/bitwes/Gut#version-links) | Fast, isolated equipment tests with assertion-level diagnostics | Medium. Review the addon version and archive checksum at each upgrade. |
| 2 · [gdtoolkit 4.8.0](https://pypi.org/project/gdtoolkit/4.8.0/) | Review touched scripts without rewriting them | Low. Check parser compatibility and the pinned regex wheel when upgrading Python. |
| 2 · [GitHub Actions](../.github/workflows/validate.yml) | Check clean imports, sidecars and both suites on pull requests | Low. Maintain the Linux editor checksum and action versions. |

## Local commands

Use the repository root. The setup script uses Python 3.12 or later. These PowerShell paths match the audited machine and last for the current shell. Substitute local paths elsewhere. The WindowsApps Python alias was inaccessible in the audited session.

```powershell
$env:GODOT_BIN = "$HOME\OneDrive\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe"
$python = "$HOME\AppData\Local\Python\pythoncore-3.15-64\python.exe"
& $python tools/setup_dev.py gut lint
& $python tools/check.py --import --all --gut
& $python tools/assets.py
```

The setup command is for a fresh checkout. It verifies the official release archive and installs only `addons/gut/`. The command-line runner needs no editor plugin activation. Lint tools live in `.venv/`. Both locations are Git-ignored. For an offline GUT install, pass `--gut-archive` with the original GitHub source tar.gz. Pip also supports a local wheel directory via `PIP_NO_INDEX` and `PIP_FIND_LINKS`.

For pixel-level sprite inspection, see [Pillow setup and verification](#pillow-for-sprite-inspection). The game and the standard asset checks run without Pillow.

For day-to-day work, choose the smallest relevant check.

```powershell
& $python tools/check.py
& $python tools/check.py RobotGearTest ModularRivetTest
& $python tools/check.py --gut
& $python tools/lint.py
& $python tools/lint.py tests/unit
git diff --check
```

Use `--import` after changing assets or installing GUT. The default test is `StartupTest`. Use names from the [test map](ARCHITECTURE.md#verification) or `--all` for the standalone suite. Use `--gut` alone for unit tests or combine it with `--all` for a full run. The standalone suite and asset checks still work without extra packages. Pass `--godot` to override `GODOT_BIN` or PATH lookup for `godot` and `godot4`.

The runner uses a separate fixed-step Godot process for each standalone test. It requires a successful exit, clean error logs and a line ending in `passed`. GUT runs in one process and must produce a fresh JUnit report with at least one case and all cases passing. Put isolated `GutTest` suites directly in `tests/unit/test_*.gd`. Imports have a 300-second timeout. Other runs default to 90 seconds each, adjustable with `--timeout`. The runner uses temporary logs and Windows AppData or Linux XDG paths. Still isolate test saves as described in [AGENTS.md](../AGENTS.md).

For a direct script check or run after import, use a writable log. In the restricted Windows session the default log rotation failed and the editor crashed.

```powershell
$log = Join-Path $env:TEMP "orchard-check-$PID.log"
& $env:GODOT_BIN --headless --path . --log-file $log --check-only --script tests/RobotGearTest.gd | Out-Host
& $env:GODOT_BIN --headless --path . --log-file $log --fixed-fps 60 --script tests/StartupTest.gd | Out-Host
```

Inspect output even on exit 0. On 4.7.1, checking `scripts/Rivet.gd` in isolation reported a missing self-reference through `Rivet.tscn`. The owning scene loaded through `RobotGearTest`. Prefer a test entry point for cyclic preloads. A parse check does not exercise signals, saves or rendered output.

## Style and continuous integration

The [style check](../tools/lint.py) runs both gdlint and gdformat in check-only mode. It defaults to changed, staged and new GDScript under `scripts/`, `tests/` and `tools/`. Pass specific files or folders, `--base <revision>` to compare against Git, or `--all` for a full review. A nonzero exit indicates findings or a tool error. Existing scripts use related declarations together, so the project skips the declaration-order rule. Both checks use 120 columns and tabs. The setup pins a Windows-compatible regex version and uses Python module entry points.

[Orchard validation](../.github/workflows/validate.yml) runs on pull requests, pushes to `master` and manual dispatch. It checks assets, verifies the Linux Godot 4.7.1 archive, installs GUT, imports and runs both test suites. New or changed UID and import sidecars fail the job. Style runs last as an advisory check against the base revision, or all files for a manual run. Graphics benchmarks remain local because results depend on hardware.

## Benchmarks

Run the probe after import. The examples use the PowerShell variables above. Output ends with one JSON record. Capture the command and graphics header with the record.

```powershell
$probe = "tools/OrchardProbe.gd"
$log = Join-Path $env:TEMP "orchard-probe-$PID.log"
& $env:GODOT_BIN --headless --path . --log-file $log --fixed-fps 60 --script $probe -- 8 mixed | Out-Host
& $env:GODOT_BIN --path . --log-file $log --windowed --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script $probe -- 8 mixed | Out-Host
& $env:GODOT_BIN --path . --log-file $log --windowed --resolution 1920x1080 --disable-vsync --audio-driver Dummy --fixed-fps 60 --script $probe -- 24 mixed pan | Out-Host
```

- Choose `2` robots for three trees or `8` / `24` for eleven. Use `basic` ground claws or `mixed` for seven heads and four equipment sets. Camera options are `center` (default), `right` and `pan`. Pan adds upgraded storage and den effects.
- The probe disables persistence before adding the game and seeds the world with 377. Idle gestures can vary. Headless uses 1,200 warmup and 1,800 measured physics ticks. Graphics uses 420 and 360. Pan measures 600 ticks. Keep input idle.
- Compare wall-clock frame intervals within the same mode, machine, renderer and viewport. Use three alternating before/after pairs. Report per-run median, p95, p99, frames above 16.67 ms, draw calls and end node counts. Check equal workloads before attributing a difference. Headless excludes GPU work. Fixed steps disable real-time synchronization. Neither establishes release FPS.

## Assets and Git

Run `tools/assets.py` to check PNG header integrity, robot and bottling sheet sizes and RGBA encoding, and the source paths in image and audio sidecars. To print uniform frame rectangles as CSV, use `& $python tools/assets.py --grid assets/clockwork_wheel.png 16 21`. This maps 336 cells of 128 × 64 pixels. The dome sheet uses painted regions and explicit pivots instead. Inspect transparency and seams in a rendered scene. See [art and baking](ART_STYLE.md#sprite-and-rig-conventions) before replacing a sheet.

Track sources alongside generated `.import` and `.uid` files. Keep `.godot/`, temporary captures and benchmarks out of commits. SVG and sidecars stay text. PNG, JPEG and WAV use binary attributes. Review `git status --short`, including untracked files, and run `git diff --check`. There is no need to renormalize existing history or change global Git settings.

### Pillow for sprite inspection

Use the project virtual environment for [Pillow](https://pillow.readthedocs.io/). On a fresh checkout, the lint setup above creates `.venv`. Install Pillow once in that environment and check the bounds of Rivet's nontransparent pixels from the repository root.

```powershell
& .\.venv\Scripts\python.exe -m pip install Pillow==13.0.0
& .\.venv\Scripts\python.exe -c "from PIL import Image; print(Image.open('assets/rivet.png').getchannel('A').getbbox())"
```

The second command reads the sprite sheet without changing it. Keep temporary contact sheets outside the Godot import tree and check alignment at game scale before replacing any source art.

## Codex workflow

The [root guide](../AGENTS.md) routes tasks to the six skills. Ask for one outcome, such as “Use orchard-robots to check claw contact in both facings.” Codex can read the skill directly under `tools/skills/` until native discovery is enabled.

For [native Codex discovery](https://developers.openai.com/codex/skills/), run this once from a PowerShell session with write access to the repository's `.agents/` directory.

```powershell
& .\.venv\Scripts\python.exe tools/setup_dev.py skills
```

The command moves the six skills to `.agents/skills/` without duplicating them. It stops on a conflicting destination. Review the move in Git and check the skill picker from the project root. No personal skills or global settings change.

## Optional trials

The following integrations are deferred and independent of the checks above.

| Tool | Benefit and adoption test | Maintenance cost |
| --- | --- | --- |
| [Godot MCP](https://github.com/Coding-Solo/godot-mcp) | Consider for repeated interactive debug sessions. For routine runs, the CLI already captures output. Trial project inspection first. | Medium to high. Review the server and Node dependencies, pin a revision, restrict tools and recheck after engine or client updates. |
| [Git LFS](https://git-lfs.com/) | The audited assets occupy about 68 MiB and the largest tracked file in that folder is 2.6 MiB. Revisit if layered masters or repeated binary revisions dominate clones. | Medium. Verify host quotas and client setup on every checkout and CI worker. Trial a narrow new pattern and a clean clone before considering migration. |

For an approved MCP trial, use a reviewed local build with [project-scoped stdio configuration](https://developers.openai.com/codex/mcp/) in a trusted checkout. Point `command` at Node, `args` at the pinned server's `build/index.js`, and its `GODOT_PATH` environment variable at the verified editor. Limit `enabled_tools` to `get_godot_version` and `get_project_info`. Compare the version, launch scene and working tree before enabling additional operations. Leave scene writes, UID rewrites and live game launches disabled. Drop the integration if it adds no value over the CLI.

## Documentation backlog

| Existing source of truth | Suggested next change |
| --- | --- |
| [Game design](GAME_DESIGN.md) | Resolve the rotten-fruit rule with a player example and matching routing test before changing balance. |
| [Art direction](ART_STYLE.md) | Add approved reference frames for both facings, the paused preview and the menu at design size when those visuals next change. |
| [Roadmap](ROADMAP.md) and [decisions](DECISIONS.md) | Give each accepted item an observable completion test. Separate proposals from approved work and record decisions when settled. |
