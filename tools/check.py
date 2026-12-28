"""Run Orchard's standalone SceneTree tests with the Godot 4.7 editor."""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
ERROR = re.compile(r"^\s*(?:(?:SCRIPT |USER |SHADER |FATAL )?ERROR:|Assertion failed)", re.M)
PASSED = re.compile(r"^.*\bpassed[.!]?\s*$", re.M)


def run(command, timeout, env=None):
    result = subprocess.run(
        command, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        encoding="utf-8", errors="replace", timeout=timeout,
    )
    if result.returncode or ERROR.search(result.stdout):
        raise RuntimeError(f"Godot exited with code {result.returncode}\n{result.stdout}")
    return result.stdout


def run_gut(base, report, timeout, env):
    print("Running GUT unit tests...", flush=True)
    output = run(base + [
        "--script", "addons/gut/gut_cmdln.gd", "-gdir=res://tests/unit",
        "-gexit", "-gdisable_colors", f"-gjunit_xml_file={report.as_posix()}",
    ], timeout, env)
    print(output.strip())
    # GUT can quit with status 0 before discovery if its classes aren't imported.
    if not report.is_file():
        raise RuntimeError("GUT produced no report. Run with --import --gut.")
    results = ET.parse(report).getroot()
    cases = results.findall(".//testcase")
    if not cases or any(case.get("status") != "pass" for case in cases):
        raise RuntimeError("GUT discovered no tests or reported incomplete tests.")
    print(f"Passed {len(cases)} GUT test(s).")


def main():
    tests = {path.stem: path for path in sorted((ROOT / "tests").glob("*Test.gd"))}
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="Test names without .gd (default StartupTest)")
    parser.add_argument("--all", action="store_true", help="Discover all tests/*Test.gd")
    parser.add_argument("--gut", action="store_true", help="Run tests/unit, optionally with --all or named tests")
    parser.add_argument("--import", dest="do_import", action="store_true",
                        help="Import resources before testing")
    parser.add_argument("--godot", default=os.getenv("GODOT_BIN") or shutil.which("godot")
                        or shutil.which("godot4"), help="Editor path (default GODOT_BIN or PATH)")
    parser.add_argument("--timeout", type=int, default=90, help="Seconds per test")
    args = parser.parse_args()
    if not args.godot:
        parser.error("Set GODOT_BIN or pass --godot with the Godot 4.7 editor path.")
    if args.timeout <= 0:
        parser.error("--timeout must be positive")
    if args.all and args.names:
        parser.error("Choose --all or individual tests.")
    if args.gut and not (ROOT / "addons/gut/gut_cmdln.gd").is_file():
        parser.error("Install the project addon with python tools/setup_dev.py gut first.")
    names = list(tests) if args.all else args.names or ([] if args.gut else ["StartupTest"])
    if (args.all and not names) or any(name not in tests for name in names):
        parser.error(f"Available tests: {', '.join(tests) or 'none found'}")

    version = run([args.godot, "--version"], 10).strip()
    if not version.startswith("4.7."):
        parser.error(f"Expected Godot 4.7.x, found {version}")
    print(f"Godot {version}", flush=True)
    with tempfile.TemporaryDirectory(prefix="orchard-check-") as temp:
        # Keep editor settings and user data private to the child processes.
        env = os.environ.copy()
        if sys.platform == "win32":
            env.update(APPDATA=temp, LOCALAPPDATA=temp)
        elif sys.platform.startswith("linux"):
            env.update(XDG_CONFIG_HOME=temp, XDG_DATA_HOME=temp, XDG_CACHE_HOME=temp)
        base = [args.godot, "--headless", "--no-header", "--path", ".",
                "--log-file", str(Path(temp) / "godot.log")]
        if args.do_import:
            print("Importing resources...", flush=True)
            print(run(base + ["--quiet", "--import"], 300, env).strip())
        if args.gut:
            run_gut(base, Path(temp) / "gut.xml", args.timeout, env)
        for name in names:
            print(f"Running {name}...", flush=True)
            output = run(base + ["--fixed-fps", "60", "--script", str(tests[name].relative_to(ROOT))],
                         args.timeout, env)
            if not PASSED.search(output):
                raise RuntimeError(f"{name} did not print a success message.\n{output}")
            print(output.strip())
    if names:
        print(f"Passed {len(names)} standalone test(s).")


if __name__ == "__main__":
    try:
        main()
    except subprocess.TimeoutExpired as exc:
        print((exc.stdout or b"").decode("utf-8", errors="replace"), file=sys.stderr)
        sys.exit(f"Godot timed out after {exc.timeout} seconds.")
    except (OSError, RuntimeError, ET.ParseError) as exc:
        sys.exit(str(exc))
