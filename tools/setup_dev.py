"""Install selected development tools inside this checkout only."""

import argparse
import hashlib
import io
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
import venv


ROOT = Path(__file__).resolve().parents[1]
GUT_VERSION = "9.7.1"
GUT_SHA256 = "6da99c4e9228d9bec3fb4bd1730a487770a989f0f511dac82a2897a964613385"
GDTOOLKIT = "gdtoolkit==4.8.0"
# The newer native Windows wheel failed to load on the development PC.
REGEX = "regex==2026.11.30"


def install_gut(archive):
    dest = ROOT / "addons/gut"
    if dest.resolve() != dest:
        sys.exit("Expected a local addons/gut directory.")
    if dest.exists():
        if ((dest / "gut_cmdln.gd").is_file()
                and f'version="{GUT_VERSION}"' in (dest / "plugin.cfg").read_text().splitlines()):
            print(f"GUT {GUT_VERSION} already installed.")
            return
        sys.exit(f"Existing addon at {dest} differs. Refusing to replace it.")

    if archive:
        data = archive.read_bytes()
    else:
        url = f"https://github.com/bitwes/Gut/archive/refs/tags/v{GUT_VERSION}.tar.gz"
        with urllib.request.urlopen(url, timeout=60) as response:
            data = response.read()
    if hashlib.sha256(data).hexdigest() != GUT_SHA256:
        sys.exit("Unexpected GUT archive checksum. Check the release before installing.")

    dest.parent.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as package:
            package.extractall(tmp, filter="data")
        addon = Path(tmp) / f"Gut-{GUT_VERSION}/addons/gut"
        if not (addon / "gut_cmdln.gd").is_file():
            sys.exit("Missing GUT command-line runner.")
        addon.rename(dest)
    print(f"Installed GUT {GUT_VERSION}. Run tools/check.py --import --gut next.")


def install_lint():
    folder = ROOT / ".venv"
    if folder.resolve() != folder:
        sys.exit("Expected a local .venv directory.")
    python = folder / ("Scripts/python.exe" if sys.platform == "win32" else "bin/python")
    if not folder.exists():
        venv.create(folder, with_pip=True)
    if not (folder / "pyvenv.cfg").is_file() or not python.is_file():
        sys.exit(f"{folder} is not a project virtual environment.")
    subprocess.run([python, "-m", "pip", "--require-virtualenv", "install", GDTOOLKIT, REGEX], check=True)
    subprocess.run([python, "-c", "import regex, gdtoolkit"], check=True)


def enable_skills():
    source = ROOT / "tools/skills"
    target = ROOT / ".agents/skills"
    names = {f"orchard-{topic}" for topic in ("assets", "feature", "performance", "robots", "tests", "ui")}
    if source.resolve() != source or target.resolve() != target:
        sys.exit("Expected local skill directories without links.")
    if not source.exists() and all((target / name / "SKILL.md").is_file() for name in names):
        print("Native skills already enabled.")
        return
    if target.exists():
        sys.exit("Refusing to merge or replace an existing skills directory.")
    if {p.name for p in source.iterdir()} != names or not all(
        (source / name / "SKILL.md").is_file() and (source / name).resolve() == source / name
        for name in names
    ):
        sys.exit("Expected only the six Orchard skills under tools/skills.")
    target.parent.mkdir(exist_ok=True)
    source.rename(target)
    print("Moved the six repository skills to .agents/skills.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tools", nargs="+", choices=["gut", "lint", "skills"])
    parser.add_argument("--gut-archive", type=Path, help="Use the official release tar.gz offline")
    args = parser.parse_args()
    try:
        if "gut" in args.tools:
            install_gut(args.gut_archive)
        if "lint" in args.tools:
            install_lint()
        if "skills" in args.tools:
            enable_skills()
    except (OSError, subprocess.CalledProcessError, tarfile.TarError) as exc:
        sys.exit(str(exc))
