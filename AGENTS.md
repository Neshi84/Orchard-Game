# Orchard Game contributor guide

Godot 4.7, GDScript, 2D. Work from the checked-out files. No chat history is required.

## Starting a task

- Read `git status --short --branch` and inspect the relevant diff and untracked files. Preserve unrelated work. Separate sessions on another checkout only see committed changes.
- Read [gameplay](docs/GAME_DESIGN.md) for player rules, [architecture](docs/ARCHITECTURE.md) for ownership, [art](docs/ART_STYLE.md) for visual work, [decisions](docs/DECISIONS.md) for constraints and [roadmap](docs/ROADMAP.md) for status.
- Follow the actual scene, script and resource references. Check scene overrides before relying on script defaults. The old six-script guide in `scripts/README.md` is historical.
- Scope edits to the request. Reuse existing rigs, UI themes, catalogs and save paths. Preserve saved IDs and provide migration coverage when changing persisted data. Keep generated `.godot/` files out of Git. Include Godot-generated UID and import sidecars with their sources.

## Verification and handoff

Use a Godot 4.7 executable from the repository root. Substitute its local path for `godot`. Import on a fresh checkout or after asset changes.

```sh
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script tests/StartupTest.gd
git diff --check
```

- Substitute the relevant test from [the test map](docs/ARCHITECTURE.md#verification). Check the success message and logs for script errors. For visual work also inspect rendered frames in a graphics-enabled run.
- Protect the player's save. Before adding a test game to the tree set `game.workshop.path = ""` for no persistence or use a private temporary file for round trips. Set `menu.save_path` before entering the menu tree in tests.
- Update the affected documentation when behavior or decisions change. Report tests, limitations and any changes left pending. Commit or push when requested.
