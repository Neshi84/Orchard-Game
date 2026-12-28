"""Run gdlint and gdformat in check-only mode on first-party GDScript."""

import argparse
import os
from pathlib import Path
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
FOLDERS = ("scripts", "tests", "tools")


def git_files(*args):
    data = subprocess.check_output(["git", *args, "--", *FOLDERS], cwd=ROOT)
    return {name for name in data.decode("utf-8").split("\0") if name.endswith(".gd")}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="*", help="Specific scripts or directories (default working changes)")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--all", action="store_true", help="Scan all project scripts")
    mode.add_argument("--base", metavar="REF", help="Include changes since this Git revision")
    args = parser.parse_args()
    if args.paths and (args.all or args.base):
        parser.error("Choose explicit paths, --all or --base.")
    python = ROOT / ".venv" / ("Scripts/python.exe" if sys.platform == "win32" else "bin/python")
    if not python.is_file():
        parser.error("Run python tools/setup_dev.py lint first.")
    paths = list(FOLDERS) if args.all else args.paths
    if not paths:
        tracked = git_files("diff", "-z", "--name-only", "--diff-filter=ACMR",
                            "--end-of-options", args.base or "HEAD")
        new = git_files("ls-files", "-z", "--others", "--exclude-standard")
        paths = sorted(tracked | new)
    if not paths:
        print("No changed GDScript files.")
        return 0
    for name in paths:
        path = (ROOT / name).resolve()
        if not path.exists() or not any(path.is_relative_to(ROOT / folder) for folder in FOLDERS):
            parser.error(f"Expected a path under scripts, tests or tools: {name}")
        if path.is_file() and path.suffix != ".gd":
            parser.error(f"Expected a .gd file: {name}")
    # Keep the parser cache local, including on restricted Windows profiles.
    env = dict(os.environ, LOCALAPPDATA=str(ROOT / ".venv"), HOME=str(ROOT / ".venv"))
    lint = subprocess.run([python, "-m", "gdtoolkit.linter", *paths], cwd=ROOT, env=env)
    fmt = subprocess.run([python, "-m", "gdtoolkit.formatter", "--check", *paths], cwd=ROOT, env=env)
    return lint.returncode or fmt.returncode


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
