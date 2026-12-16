#!/usr/bin/env python3
"""Translate the Vita port's Cg shaders (shaders/*.cg) to GLSL ES 1.00 (shaders_gles/*.glsl).

The shaders use a small, regular Cg subset, so this is a mechanical rewrite:
  float2/3/4 -> vec2/3/4, float4x4 -> mat4, lerp -> mix, tex2D -> texture2D, saturate -> clamp,
  clip(x) -> discard test, (int)x -> int(x), 1.0f -> 1.0,
  mul(v, M) -> (M * v)   (the matrices are uploaded column-major, so Cg's v*M is GLSL's M*v),
  main()'s attribute / varying parameters -> attribute / varying declarations,
  fragment `return e;` in main -> gl_FragColor = e.
Usage: cg2gles.py <shaders dir> <out dir>
"""
import re, sys, pathlib

def split_args(s):
    out, depth, cur = [], 0, ""
    for ch in s:
        if ch == "(": depth += 1
        elif ch == ")": depth -= 1
        if ch == "," and depth == 0:
            out.append(cur.strip()); cur = ""
        else:
            cur += ch
    if cur.strip(): out.append(cur.strip())
    return out

def find_close(s, i):
    depth = 0
    for j in range(i, len(s)):
        if s[j] == "(": depth += 1
        elif s[j] == ")":
            depth -= 1
            if depth == 0: return j
    raise ValueError("unbalanced")

def rewrite_call(src, name, fn):
    out, i = "", 0
    pat = re.compile(r"\b" + name + r"\s*\(")
    while True:
        m = pat.search(src, i)
        if not m:
            return out + src[i:]
        open_i = m.end() - 1
        close_i = find_close(src, open_i)
        inner = rewrite_call(src[open_i + 1:close_i], name, fn)
        out += src[i:m.start()] + fn(split_args(inner))
        i = close_i + 1

TYPES = [("float4x4", "mat4"), ("float2", "vec2"), ("float3", "vec3"), ("float4", "vec4")]

def convert(text, stage):
    # Drop comments' trailing noise but keep them (harmless). Split off main().
    m = re.search(r"^(void|float4)\s+main\s*\(", text, re.M)
    head, main_src = text[:m.start()], text[m.start():]
    sig_open = main_src.index("(")
    sig_close = find_close(main_src, sig_open)
    sig = re.sub(r"//[^\n]*", "", main_src[sig_open + 1:sig_close])
    body = main_src[sig_close + 1:]
    decls = []
    for p in split_args(sig):
        p = p.strip()
        if not p: continue
        pm = re.match(r"(\w+)\s+(out\s+)?(\w+)\s*(?::\s*(\w+))?$", p)
        if not pm: raise SystemExit(f"cannot parse parameter {p!r}")
        ty, is_out, name, sem = pm.groups()
        if name == "gl_Position":
            continue
        if stage == "vert":
            decls.append(("varying" if is_out else "attribute") + f" {ty} {name};")
        else:
            decls.append(f"varying {ty} {name};")
    # fragment main: strip ': COLOR' return semantic, turn returns into gl_FragColor
    if stage == "frag":
        body = re.sub(r"^\s*:\s*COLOR", "", body)
        body = re.sub(r"\breturn\s+([^;]+);", r"{ gl_FragColor = \1; return; }", body)
    body = "void main()" + body
    code = head + "\n".join(decls) + "\n" + body
    code = rewrite_call(code, "mul", lambda a: f"({a[1]} * {a[0]})")
    code = rewrite_call(code, "clip", lambda a: f"if (({a[0]}) < 0.0) discard")
    code = re.sub(r"\(int\)\s*([A-Za-z_][\w.]*)", r"int(\1)", code)
    for cg, gl in TYPES:
        code = re.sub(r"\b" + cg + r"\b", gl, code)
    code = re.sub(r"\bsampler2D\b", "sampler2D", code)
    code = re.sub(r"\blerp\b", "mix", code)
    code = re.sub(r"\btex2D\b", "texture2D", code)
    code = re.sub(r"\bfrac\b", "fract", code)
    # literals: 1.0f / 2f / 1e-6f -> plain
    code = re.sub(r"(\d+\.\d*|\.\d+)([eE][+-]?\d+)?f\b", r"\1\2", code)
    code = re.sub(r"\b(\d+)([eE][+-]?\d+)f\b", r"\1.0\2", code)
    code = re.sub(r"\b(\d+)f\b", r"\1.0", code)
    pre = "#ifdef GL_ES\n"
    if stage == "frag":
        pre += "#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision highp float;\n#else\nprecision mediump float;\n#endif\n"
    else:
        pre += "precision highp float;\n"
    pre += "#endif\n#define saturate(x) clamp((x), 0.0, 1.0)\n"
    return pre + code

def main():
    src, dst = map(pathlib.Path, sys.argv[1:3])
    dst.mkdir(parents=True, exist_ok=True)
    for f in sorted(src.glob("*.cg")):
        stage = "vert" if ".vert." in f.name else "frag"
        out = dst / f.name.replace(".cg", ".glsl")
        out.write_text(convert(f.read_text(), stage))
        print("wrote", out.name)

if __name__ == "__main__":
    main()
