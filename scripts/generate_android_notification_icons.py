#!/usr/bin/env python3
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path


DENSITY_SIZES = {
    "mdpi": 24,
    "hdpi": 36,
    "xhdpi": 48,
    "xxhdpi": 72,
    "xxxhdpi": 96,
}


def run(cmd: list[str]) -> None:
    subprocess.run(cmd, check=True)


def resize_with_sips(src: Path, dst: Path, size: int) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    run(["sips", "-z", str(size), str(size), str(src), "--out", str(dst)])


def generate_set(src: Path, res_root: Path, icon_name: str) -> None:
    # Base drawable fallback
    resize_with_sips(src, res_root / "drawable" / f"{icon_name}.png", 96)
    for density, size in DENSITY_SIZES.items():
        resize_with_sips(
            src,
            res_root / f"drawable-{density}" / f"{icon_name}.png",
            size,
        )


def main() -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Generate Android notification icons (all densities) "
            "from a source PNG using macOS sips."
        )
    )
    parser.add_argument(
        "--source",
        default="assets/logo.png",
        help="Path to source PNG logo. Default: assets/logo.png",
    )
    parser.add_argument(
        "--res-root",
        default="android/app/src/main/res",
        help="Android res root. Default: android/app/src/main/res",
    )
    parser.add_argument(
        "--names",
        default="ic_notification,ic_stat_adhan",
        help="Comma-separated icon names to generate",
    )
    args = parser.parse_args()

    if shutil.which("sips") is None:
        print("Error: 'sips' command not found. This script is for macOS.", file=sys.stderr)
        return 1

    source = Path(args.source).resolve()
    if not source.exists():
        print(f"Error: source file not found: {source}", file=sys.stderr)
        return 1

    res_root = Path(args.res_root).resolve()
    if not res_root.exists():
        print(f"Error: res root not found: {res_root}", file=sys.stderr)
        return 1

    names = [name.strip() for name in args.names.split(",") if name.strip()]
    if not names:
        print("Error: no icon names provided.", file=sys.stderr)
        return 1

    for name in names:
        generate_set(source, res_root, name)
        print(f"Generated notification icon set: {name}")

    print("Done.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
