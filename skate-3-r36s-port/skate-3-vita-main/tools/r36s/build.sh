#!/usr/bin/env bash
# Builds the R36S binary (aarch64 Linux, glibc 2.28 so it runs on ArkOS) and the PortMaster zip.
# Needs: Rust (stable, with the aarch64-unknown-linux-gnu target), python3, and `pip install ziglang cargo-zigbuild`.
set -euo pipefail
cd "$(dirname "$0")/../.."
STUBS="$(mktemp -d)"
python3 tools/r36s/make_stubs.py "$STUBS"
export RUSTUP_TOOLCHAIN="${RUSTUP_TOOLCHAIN:-stable}"   # the repository pins nightly for the Vita build
export RUSTFLAGS="-C link-arg=-L$STUBS ${RUSTFLAGS:-}"
cargo zigbuild --release --target aarch64-unknown-linux-gnu.2.28 -p skate-vita --features r36s
install -D target/aarch64-unknown-linux-gnu/release/skate-vita portmaster/skate3/skate3.aarch64
python3 -m ziglang objcopy --strip-all portmaster/skate3/skate3.aarch64 portmaster/skate3/skate3.aarch64.stripped && mv portmaster/skate3/skate3.aarch64.stripped portmaster/skate3/skate3.aarch64
mkdir -p dist && rm -f dist/skate3-r36s.zip
(cd portmaster && zip -r ../dist/skate3-r36s.zip "Skate 3.sh" skate3 -x 'skate3/skatevita/*' >/dev/null)
echo "built dist/skate3-r36s.zip"
