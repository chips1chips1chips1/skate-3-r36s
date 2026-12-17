#!/usr/bin/env python3
"""Is this folder usable as the player's Skate 3 DLC folder?  (read-only)

  python3 tools/r36s/dlc_check.py "/path/to/Skate_3_DLC"

Skate 3's downloadable maps come as Xbox 360 content packages (STFS files). The converter finds them by their header,
whatever the files are called, anywhere under the folder. Exit code 0: at least one package with maps was found.
1: none (the reason is printed). Uses the reference engine's own package reader (setup-references.sh clones it).
"""
import os
import pathlib
import sys


def engine_root():
    env = os.environ.get("SK8_ENGINE")
    if env:
        return pathlib.Path(env)
    return pathlib.Path(__file__).resolve().parents[2].parent / "skate-3-rust-engine"


def main(argv):
    if len(argv) != 2:
        print(__doc__)
        return 2
    folder = pathlib.Path(argv[1])
    if not folder.is_dir():
        print(f"DLC folder not found: {folder}")
        return 1
    root = engine_root()
    sys.path.insert(0, str(root))
    try:
        from tools.asset_pipeline import dlc
    except Exception as error:  # the reference engine is missing or changed
        print(f"cannot load the DLC reader from {root}: {error}")
        return 2
    try:
        packages = dlc.packages(folder)
    except Exception as error:
        print(f"{folder}: could not read it ({error})")
        return 1
    with_maps = []
    for package in packages:
        try:
            has = any(dlc.has_maps(dlc.big_paths(package, e)) for e in package.files() if e.path.lower().endswith(".big"))
        except Exception:
            has = False
        print(f"  {package.display_name or '(no name)'}  [{package.path.name}]  {'maps' if has else 'no maps'}")
        if has:
            with_maps.append(package)
    print(f"{folder}: {len(packages)} Skate 3 DLC packages, {len(with_maps)} with maps")
    if not with_maps:
        loose = any(p.suffix.lower() == ".header" for p in folder.rglob("*"))
        if loose:
            print("  This looks like content Xenia already unpacked (.header files). The converter needs the original")
            print("  Xbox 360 packages (single files, usually without an extension). Use the Xbox 360 folder instead.")
        elif not packages:
            print("  No Skate 3 DLC package was found here. The files should be Xbox 360 content packages")
            print("  (title 454108E6, marketplace content), as copied off an Xbox 360 or from a Xenia content folder.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
