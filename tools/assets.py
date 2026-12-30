"""Check Orchard asset metadata or print a row-major PNG frame map. Never write images."""

import argparse
import csv
from pathlib import Path
import struct
import sys
import zlib


ROOT = Path(__file__).resolve().parents[1]
# Source pixel coordinates are embedded in the rig and its animation clips.
SHEETS = {
    "bottling_station.png": (1536, 1024),
    "warehouse.png": (1312, 1199),
    "rivet.png": (1920, 819),
    "robot_helper_kettle.png": (1312, 1199),
    "robot_domes.png": (1536, 1024),
    "clockwork_wheel.png": (16 * 128, 21 * 64),
}


def png_header(path):
    with path.open("rb") as stream:
        data = stream.read(33)
    if (len(data) != 33 or data[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"
            or zlib.crc32(data[12:29]) != int.from_bytes(data[29:33], "big")):
        raise ValueError(f"{path}: invalid PNG header")
    width, height, _, color_type = struct.unpack(">IIBB", data[16:26])
    if not width or not height:
        raise ValueError(f"{path}: empty PNG")
    return width, height, color_type


def frame_map(path, columns, rows):
    width, height, _ = png_header(path)
    if columns < 1 or rows < 1 or width % columns or height % rows:
        raise ValueError(f"Grid must divide {width}x{height} into whole cells")
    w, h = width // columns, height // rows
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(["frame", "x", "y", "width", "height"])
    for i in range(columns * rows):
        writer.writerow([i, i % columns * w, i // columns * h, w, h])


def check():
    assets = ROOT / "assets"
    pngs = sorted(assets.rglob("*.png"))
    for path in pngs:
        png_header(path)
    for name, size in SHEETS.items():
        width, height, color = png_header(assets / name)
        if (width, height) != size or color != 6:
            raise ValueError(f"{name}: expected {size[0]}x{size[1]} RGBA. Check the rig before reimport.")

    imports = [ROOT / "icon.svg"] + [p for p in assets.rglob("*")
                                     if p.suffix.lower() in {".png", ".jpeg", ".jpg", ".svg", ".wav"}]
    for path in imports:
        sidecar = path.with_name(path.name + ".import")
        expected = f'source_file="res://{path.relative_to(ROOT).as_posix()}"'
        if expected not in sidecar.read_text(encoding="utf-8").splitlines():
            raise ValueError(f"{sidecar}: source_file does not match. Reimport with Godot.")
    print(f"Checked {len(pngs)} PNG headers, {len(SHEETS)} sprite sheets and {len(imports)} import paths.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--grid", nargs=3, metavar=("PNG", "COLUMNS", "ROWS"),
                        help="Print CSV rectangles for a uniform grid without margins or gaps")
    args = parser.parse_args()
    try:
        if args.grid:
            image, cols, rows = args.grid
            frame_map(Path(image), int(cols), int(rows))
        else:
            check()
    except (OSError, ValueError) as exc:
        sys.exit(str(exc))
