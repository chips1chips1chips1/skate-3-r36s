#!/usr/bin/env python3
"""Stops the build early, with a clear message, if the renderer or platform code uses a GL or SDL function that the
linker stub lists (gles_symbols.txt, sdl_symbols.txt) do not name. A missing name otherwise shows up only as a long
linker error at the very end of a build."""
import glob, re, sys

here = "tools/r36s/"
gl = set(open(here + "gles_symbols.txt").read().split())
sdl = set(open(here + "sdl_symbols.txt").read().split())
used_gl, used_sdl = set(), set()
for pattern in ("crates/vita-render/src/**/*.rs", "crates/vita-platform/src/**/*.rs"):
    for path in glob.glob(pattern, recursive=True):
        text = open(path, errors="ignore").read()
        used_gl |= set(re.findall(r'fn (gl[A-Z]\w*)\s*\(', text)) | set(re.findall(r'link_name = "(gl\w+)"', text))
        used_sdl |= set(re.findall(r'fn (SDL_\w+)\s*\(', text))
# Declared but not called anywhere: never linked.
unused = {"glShaderBinary", "glBufferData_raw"}
missing_gl = sorted(used_gl - gl - unused)
missing_sdl = sorted(used_sdl - sdl)
if missing_gl or missing_sdl:
    print("ERROR: these functions are used but not listed for the linker:", *missing_gl, *missing_sdl)
    print("Add them to tools/r36s/gles_symbols.txt or sdl_symbols.txt.")
    sys.exit(1)
print("symbol lists ok")
