#!/usr/bin/env python3
"""Builds link-time stub libraries (libSDL2.so, libGLESv2.so) so the aarch64 binary can be linked on any PC.
The stubs carry the SONAMEs of the real libraries (libSDL2-2.0.so.0, libGLESv2.so.2), so the binary records the
right DT_NEEDED entries and uses the device's own SDL2 and Mali GLES at run time. The stubs are never shipped.
Usage: make_stubs.py <out dir>    (needs `pip install ziglang`)"""
import pathlib, subprocess, sys, tempfile

here = pathlib.Path(__file__).parent
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for lib, soname, symbols in [("libSDL2.so", "libSDL2-2.0.so.0", "sdl_symbols.txt"), ("libGLESv2.so", "libGLESv2.so.2", "gles_symbols.txt")]:
    names = [n for n in (here / symbols).read_text().split() if n]
    with tempfile.TemporaryDirectory() as d:
        c = pathlib.Path(d) / "stub.c"
        c.write_text("".join(f"void {n}(void) {{}}\n" for n in names))
        subprocess.check_call([sys.executable, "-m", "ziglang", "cc", "-target", "aarch64-linux-gnu.2.28", "-shared", "-nostdlib",
                               f"-Wl,-soname,{soname}", "-o", str(out / lib), str(c)])
print("stubs in", out)
