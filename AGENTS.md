# Orchard Game contributor guide

Godot 4.7, GDScript, 2D. Start with `git status --short --branch`. Inspect relevant diffs and untracked files, preserve unrelated work and use the checked-out scene overrides as the source of truth.

## Choose context

Use the matching `orchard-<topic>` skill in `.agents/skills/`. If native discovery is unavailable, read its `SKILL.md` directly from there or from `tools/skills/` before migration. Load another only for a separate part of the request.

| Topic | Task |
| --- | --- |
| `feature` | Gameplay rules, progression, world behavior |
| `robots` | Rivet rig, tools, equipment and customization |
| `ui` | Menus, panels, layout and input |
| `assets` | Source images, atlases and imports |
| `performance` | Profiling and measured optimization |
| `tests` | Writing or diagnosing regression tests |

Consult relevant sections of [gameplay](docs/GAME_DESIGN.md), [architecture](docs/ARCHITECTURE.md), [art](docs/ART_STYLE.md), [decisions](docs/DECISIONS.md) or [roadmap](docs/ROADMAP.md). Reuse rigs, themes, catalogs and save paths. Development saves are disposable. A breaking change may reset progress without a migration. Verify saving and loading within the current build and report any required reset.

## Verification and handoff

In tests and probes, set `game.workshop.path = ""` or a private temporary path for round trips **before tree entry**. Set `menu.save_path` to a private path before menu tree entry. Opening Game directly can autosave.

From the root, choose [mapped tests](docs/ARCHITECTURE.md#verification). Use [local setup](docs/DEVELOPMENT.md#local-commands) for Python and `GODOT_BIN`. Include `--import` on a fresh checkout or after asset changes.

```sh
python tools/check.py StartupTest
python tools/check.py --gut
python tools/lint.py
git diff --check
```

Use `--all --gut` for broad changes. Lint is advisory. Inspect rendered frames for visual changes. Include `.uid` and `.import` sidecars, exclude `.godot/` and update affected docs. Report checks and limitations. Commit or push only when requested.
