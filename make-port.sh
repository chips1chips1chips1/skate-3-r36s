#!/usr/bin/env bash
# One command to turn your own Skate 3 ISO into a ready-to-copy R36S port folder.
#
#   bash tools/r36s/make-port.sh "/mnt/b/downloads/skate3/Skate 3.iso"      # everything
#   QUICK=1 bash tools/r36s/make-port.sh "/mnt/.../Skate 3.iso"             # first boot test: fewer packs, much faster
#   bash tools/r36s/make-port.sh --clean                                    # also delete the big temporary files
#
# The ISO path can also come from the SKATE_ISO variable (the Windows launcher uses that), and --clean from
# SKATE_CLEAN=1. --clean frees tens of GB once the packs are baked; it only deletes work files, never the packs, the
# ISO or the finished port folder.
#
# Run it from anywhere inside WSL (Ubuntu). It skips whatever is already done, so if it stops you can run it
# again and it carries on. Output: ~/skate/Skate3_port_ready/ (copy its CONTENTS into the SD card's ports folder).
set -euo pipefail
cd "$(dirname "$0")/../.."
CLEAN="${SKATE_CLEAN:-}"
ARGS=()
for a in "$@"; do case "$a" in --clean) CLEAN=1 ;; *) ARGS+=("$a") ;; esac; done
ISO="${ARGS[0]:-${SKATE_ISO:-}}"
[ -n "$ISO" ] || { echo "usage: make-port.sh \"/path/to/Skate 3.iso\"   (WSL paths look like /mnt/b/downloads/...)"; exit 1; }
[ -f "$ISO" ] || { echo "ISO not found: $ISO (WSL paths look like /mnt/b/downloads/...)"; exit 1; }
G=../game_data
READY=../Skate3_port_ready
step() { printf '\n=== %s ===\n' "$*"; }

step "1/7 tools"
need=""
for c in git curl unzip cmake cc python3 pip3 zip; do command -v "$c" >/dev/null || need="$need $c"; done
if [ -n "$need" ]; then
  echo "installing:$need"
  sudo apt-get update -qq
  sudo apt-get install -y git curl unzip build-essential cmake python3 python3-numpy python3-pil zip python3-pip
fi
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
if ! command -v cargo >/dev/null; then
  echo "installing Rust (rustup)"
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal
  . "$HOME/.cargo/env"
fi
[ -d ../skate-3-rust-engine ] || bash scripts/setup-references.sh
mkdir -p "$G"

OUT="$G/SKATEVITA"
WANT=quick; [ -z "${QUICK:-}" ] && WANT=full
# A finished bake leaves a stamp: ".complete-full" covers a quick run too. With it, the ISO and the big work files
# are not needed any more.
done_bake=""
[ -f "$OUT/.complete-full" ] && done_bake=1
[ "$WANT" = quick ] && [ -f "$OUT/.complete-quick" ] && done_bake=1
convert_all() {
step "2/7 extract the ISO"
if [ ! -f "$G/skate3_x360/default.xex" ]; then
  [ -d "$G/tools/extract-xiso" ] || git clone https://github.com/XboxDev/extract-xiso "$G/tools/extract-xiso"
  cmake -S "$G/tools/extract-xiso" -B "$G/tools/extract-xiso/build" >/dev/null
  cmake --build "$G/tools/extract-xiso/build" >/dev/null
  "$G/tools/extract-xiso/build/extract-xiso" -x "$ISO" -d "$G/skate3_x360"
else echo "already extracted"; fi

step "3/7 convert the disc"
V="$G/prepared/tools/vgmstream-cli"
if [ ! -f "$V/.complete" ]; then
  mkdir -p "$V"
  curl -L -o "$V/linux.zip" https://github.com/vgmstream/vgmstream/releases/download/r2117/vgmstream-linux.zip
  unzip -o "$V/linux.zip" -d "$V" && mv "$V/vgmstream-cli" "$V/vgmstream-cli.exe" && chmod +x "$V/vgmstream-cli.exe" && touch "$V/.complete"
fi
if [ ! -f "$G/prepared/installation.json" ]; then
  python3 ../skate-3-rust-engine/tools/prepare_assets.py --game-root "$G/skate3_x360" --output "$G/prepared" --game-exe /bin/true
else echo "already converted"; fi
INSTALL="$G/prepared/$(python3 -c "import json; print(json.load(open('$G/prepared/installation.json'))['directory'])")"
echo "INSTALL=$INSTALL"
[ -f "$INSTALL/assets/private/menu-tables.json" ] || \
  cargo run --release --manifest-path tools/menu-tables/Cargo.toml -- "$G/skate3_x360/default.xex" "$INSTALL/assets/private/menu-tables.json"

step "4/7 menu screens, object catalog, customization data"
C="$INSTALL/assets/private/stock/skater-collections.json"
if [ ! -d "$G/ui-screens" ]; then
  python3 tools/prepare_menu_screens.py --game "$G/skate3_x360" --assets "$INSTALL/assets" --work "$G/menu-movies-work"
  for s in hud2/manualmeter hud2/trickanalyser hud2/hudminimap; do
    python3 tools/prepare_ui_screen.py --game "$G/skate3_x360" --collections "$C" --output "$G/ui-screens" --bundle "data/fe/source/screens/$s"
    python3 tools/link_ui_screen.py --game "$G/skate3_x360" --collections "$C" --output "$G/ui-screens" --screen "${s##*/}"
  done
else echo "menu screens already done"; fi
if [ -z "${QUICK:-}" ]; then
  python3 tools/prepare_object_catalog.py --game "$G/skate3_x360" --assets "$INSTALL/assets" || echo "(object catalog: SkatePark_Spawner failure is normal)"
  (cd ../skate-3-rust-engine && python3 -m tools.asset_pipeline.customiser_setup --game "../game_data/skate3_x360" --assets "../game_data/prepared/$(basename "$INSTALL")/assets")
  python3 tools/cas_set.py --game "$G/skate3_x360" --assets "$INSTALL/assets"
  python3 tools/cas_thumbs.py --game "$G/skate3_x360" --assets "$INSTALL/assets"
  python3 tools/cas_stamps.py --game "$G/skate3_x360" --assets "$INSTALL/assets"
fi

step "5/7 bake the packs (R36S textures)"
export VITA_BAKE_TEXTURES=r36s
OUT="$G/SKATEVITA"
# Packs baked without the R36S texture switch would show black textures: start over if the folder has none of ours.
if [ -d "$OUT" ] && [ ! -f "$OUT/.r36s" ]; then echo "old packs were not baked for the R36S: rebaking"; rm -rf "$OUT"; fi
mkdir -p "$OUT"; touch "$OUT/.r36s"
cargo build --release -p vita-bake
B=target/release/vita-bake
bake() { local pak="$1"; shift; if [ -f "$OUT/$pak" ]; then echo "$pak: already baked"; else echo "baking $pak"; "$B" "$@"; fi; }
bake sim.pak       sim    "$INSTALL/assets" "$OUT"
bake skater.pak    skater "$INSTALL/assets/private/skater.glb" "$OUT"
bake ui.pak        ui     "$INSTALL/assets" "$OUT" "$G/ui-screens"
bake map_StartPark.pak maps "$INSTALL" "$OUT"
if [ -z "${QUICK:-}" ]; then
  bake district_University.pak district "$INSTALL" "$OUT"
  bake props.pak       props      "$INSTALL" "$OUT"
  bake living.pak      living     "$INSTALL" "$OUT"
  bake sound.pak       audio      "$INSTALL/assets/private/audio" "$OUT"
  bake ambience.pak    ambience   "$INSTALL/assets/private/audio" "$OUT"
  bake trickguide.pak  trickguide "$INSTALL" "$OUT"
  bake catalog.pak     catalog    "$INSTALL" "$OUT"
  bake cas.pak         cas        "$INSTALL" "$OUT"
fi

  touch "$OUT/.complete-$WANT"
}
if [ -n "$done_bake" ]; then
  echo
  echo "=== 2-5/7 conversion ==="
  echo "the packs are already baked: skipping the conversion"
else
  convert_all
fi

step "6/7 build the game binary"
# Always run the build: cargo only recompiles what changed, so this is quick when nothing did.
rustup toolchain install stable >/dev/null 2>&1 || true
rustup target add aarch64-unknown-linux-gnu --toolchain stable >/dev/null 2>&1 || true
command -v cargo-zigbuild >/dev/null || pip install --break-system-packages ziglang cargo-zigbuild
export PATH="$PATH:$HOME/.local/bin"
RUSTUP_TOOLCHAIN=stable bash tools/r36s/build.sh || true
[ -f portmaster/skate3/skate3.aarch64 ] || { echo "the binary did not build: send me the last lines above"; exit 1; }

step "7/7 assemble the port folder"
rm -rf "$READY"; mkdir -p "$READY/skate3/skatevita"
cp "portmaster/Skate 3.sh" "$READY/"
cp portmaster/skate3/skate3.aarch64 portmaster/skate3/port.json portmaster/skate3/README.md "$READY/skate3/"
cp "$OUT"/*.pak "$OUT"/*.idx "$READY/skate3/skatevita/" 2>/dev/null || cp "$OUT"/* "$READY/skate3/skatevita/"
cat > "$READY/START HERE.txt" <<'TXT'
SKATE 3 ON THE R36S - HOW TO INSTALL

1. Open the ports folder on your SD card (it is called "ports", inside "roms" or "roms2").
2. Copy everything that is in THIS folder into it:
     Skate 3.sh      and      the skate3 folder
   Say yes if it asks to merge folders or replace files.
3. Put the SD card back in the console, restart EmulationStation, and start "Skate 3" from the Ports menu.

If it does not start, send the file  ports/skate3/log.txt  to whoever is helping you.
Your saves and settings live in  ports/skate3/skatevita  - copy that folder somewhere safe before you update.
TXT

if [ -n "$CLEAN" ]; then
  step "cleaning up temporary files"
  before=$(du -sm "$G" 2>/dev/null | cut -f1)
  # Only work files: the raw disc files, the converted copy and the menu work folders. The finished packs
  # (SKATEVITA), the ISO and the port folder are not touched, and neither is the downloaded tool source.
  rm -rf "$G/skate3_x360" "$G/prepared" "$G/menu-movies-work" "$G/ui-screens"
  after=$(du -sm "$G" 2>/dev/null | cut -f1)
  echo "freed about $((before - after)) MB"
fi

echo
echo "DONE. Copy the CONTENTS of this folder into the SD card's ports folder:"
command -v wslpath >/dev/null && wslpath -w "$(cd "$READY" && pwd)" || (cd "$READY" && pwd)
du -sh "$READY"
