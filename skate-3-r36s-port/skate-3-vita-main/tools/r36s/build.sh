#!/usr/bin/env bash
# Builds the R36S binary (aarch64 Linux, glibc 2.28 so it runs on ArkOS) and the PortMaster zip.
# Needs: Rust (pinned version below, with aarch64-unknown-linux-gnu target), python3, ziglang, and cargo-zigbuild.
set -euo pipefail
cd "$(dirname "$0")/../.."

# Pin versions here when you are ready to lock them down (empty = use whatever is installed).
PINNED_RUST_VERSION="${PINNED_RUST_VERSION:-}"
PINNED_ZIGLANG_VERSION="${PINNED_ZIGLANG_VERSION:-}"
PINNED_CARGO_ZIGBUILD_VERSION="${PINNED_CARGO_ZIGBUILD_VERSION:-}"

if [ -n "$PINNED_RUST_VERSION" ]; then
  export RUSTUP_TOOLCHAIN="$PINNED_RUST_VERSION"
else
  export RUSTUP_TOOLCHAIN="${RUSTUP_TOOLCHAIN:-stable}"   # the repository pins nightly for the Vita build
fi

if [ -n "$PINNED_ZIGLANG_VERSION" ]; then
  actual_ziglang="$(python3 -m pip show ziglang 2>/dev/null | awk '/^Version:/ {print $2}')"
  if [ "$actual_ziglang" != "$PINNED_ZIGLANG_VERSION" ]; then
    echo "ERROR: ziglang version mismatch (expected $PINNED_ZIGLANG_VERSION, got ${actual_ziglang:-none})" >&2
    exit 1
  fi
fi

if [ -n "$PINNED_CARGO_ZIGBUILD_VERSION" ]; then
  actual_czb="$(cargo-zigbuild --version 2>/dev/null | awk '{print $2}')"
  if [ "$actual_czb" != "$PINNED_CARGO_ZIGBUILD_VERSION" ]; then
    echo "ERROR: cargo-zigbuild version mismatch (expected $PINNED_CARGO_ZIGBUILD_VERSION, got ${actual_czb:-none})" >&2
    exit 1
  fi
fi

python3 tools/r36s/check_symbols.py

STUBS="$(mktemp -d)"
trap 'rm -rf "$STUBS"' EXIT
python3 tools/r36s/make_stubs.py "$STUBS"

export RUSTFLAGS="-C link-arg=-L$STUBS ${RUSTFLAGS:-}"
cargo zigbuild --release --target aarch64-unknown-linux-gnu.2.28 -p skate-vita --features r36s
install -D target/aarch64-unknown-linux-gnu/release/skate-vita portmaster/skate3/skate3.aarch64
# Stripping only makes the file smaller; it is fine to skip. The host's plain `strip` cannot read an aarch64 binary
# ("Unable to recognise the architecture"), so only a tool that can is used.
STRIP_BIN=""
for t in aarch64-linux-gnu-strip llvm-strip llvm-strip-21 llvm-strip-20 llvm-strip-19 llvm-strip-18; do
  if command -v "$t" >/dev/null 2>&1; then STRIP_BIN="$t"; break; fi
done
if [ -n "$STRIP_BIN" ]; then
  "$STRIP_BIN" --strip-all portmaster/skate3/skate3.aarch64 -o portmaster/skate3/skate3.aarch64.stripped && mv portmaster/skate3/skate3.aarch64.stripped portmaster/skate3/skate3.aarch64 || rm -f portmaster/skate3/skate3.aarch64.stripped
else
  echo "(no aarch64-capable strip tool found: leaving the binary unstripped, it only makes the file bigger)"
fi
mkdir -p dist && rm -f dist/skate3-r36s.zip
(cd portmaster && zip -r ../dist/skate3-r36s.zip "Skate 3.sh" skate3 -x 'skate3/skatevita/*' >/dev/null)
echo "built dist/skate3-r36s.zip"