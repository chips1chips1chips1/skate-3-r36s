#!/usr/bin/env bash
# One command to turn your own Skate 3 ISO into a ready-to-copy R36S port folder.
#
#   bash tools/r36s/make-port.sh "/path/to/Skate 3.iso"      # everything
#   QUICK=1 bash tools/r36s/make-port.sh "/mnt/.../Skate 3.iso"             # first boot test: fewer packs, much faster
#   bash tools/r36s/make-port.sh --clean                                    # also delete the big temporary files
#
# The ISO path can also come from the SKATE_ISO variable (the Windows launcher uses that), and --clean from
# SKATE_CLEAN=1. --clean frees tens of GB once the packs are baked; it only deletes work files, never the packs, the
# ISO or the finished port folder.
#
# DLC maps (the player's own Skate 3 downloadable content): put the Xbox 360 content packages in a folder called
# Skate_3_DLC... next to the ISO (or a folder called dlc), or name the folder with SKATE_DLC="/mnt/.../folder" (several
# folders: separate them with a colon, the first usable one is used; SKATE_DLC=none skips DLC). Packages are found by
# their header, whatever the files are called. Adding DLC later converts everything again, once.
#
# Run it from anywhere inside WSL (Ubuntu). It skips whatever is already done, so if it stops you can run it
# again and it carries on. Output: ~/skate/Skate3_port_ready/ (copy its CONTENTS into the SD card's ports folder).
set -euo pipefail
cd "$(dirname "$0")/../.."
CLEAN="${SKATE_CLEAN:-}"
ARGS=()
for a in "$@"; do case "$a" in --clean) CLEAN=1 ;; *) ARGS+=("$a") ;; esac; done
ISO="${ARGS[0]:-${SKATE_ISO:-}}"
[ -n "$ISO" ] || { echo "usage: make-port.sh \"/path/to/Skate 3.iso\"   (WSL paths look like /mnt/c/...)"; exit 1; }
[ -f "$ISO" ] || { echo "ISO not found: $ISO (WSL paths look like /mnt/c/...)"; exit 1; }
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
# Rust is installed here when it is missing, so nobody has to do it by hand.
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
if ! command -v cargo >/dev/null || ! command -v rustup >/dev/null; then
  echo "installing Rust (this is automatic; it takes a minute or two)"
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal
  . "$HOME/.cargo/env"
fi
command -v cargo >/dev/null || { echo "Rust could not be installed (is the internet on?). Run this again, or send the lines above to whoever is helping you."; exit 1; }
rustup toolchain install stable --profile minimal >/dev/null 2>&1 || true
rustup target add aarch64-unknown-linux-gnu --toolchain stable >/dev/null 2>&1 || true
export PATH="$PATH:$HOME/.local/bin"
pip_install() { python3 -m pip install --user --break-system-packages "$@" || python3 -m pip install --user "$@"; }
[ -d ../skate-3-rust-engine ] || bash scripts/setup-references.sh
mkdir -p "$G"

step "DLC maps"
DLC_DIR=""
if [ "${SKATE_DLC:-}" != none ]; then
  cands=()
  if [ -n "${SKATE_DLC:-}" ]; then
    IFS=: read -ra cands <<< "$SKATE_DLC"
  else
    iso_dir="$(dirname "$ISO")"
    for d in "$iso_dir"/Skate_3_DLC* "$iso_dir"/dlc "$G"/dlc; do [ -d "$d" ] && cands+=("$d"); done
  fi
  for d in ${cands[@]+"${cands[@]}"}; do
    echo "checking DLC folder: $d"
    if python3 tools/r36s/dlc_check.py "$d"; then DLC_DIR="$d"; break; fi
  done
  if [ ${#cands[@]} -gt 0 ] && [ -z "$DLC_DIR" ]; then echo "(no usable DLC found: continuing without DLC maps)"; fi
  if [ ${#cands[@]} -eq 0 ]; then echo "no DLC folder given or found next to the ISO: continuing without DLC maps"; fi
fi
DLC_SIG=none
if [ -n "$DLC_DIR" ]; then
  export SKATE3_DLC_DIR="$DLC_DIR"
  DLC_SIG="$(cd "$DLC_DIR" && find . -type f -printf '%P|%s\n' | LC_ALL=C sort | sha256sum | cut -c1-16)"
  echo "DLC: using $DLC_DIR (id $DLC_SIG)"
else
  unset SKATE3_DLC_DIR
fi

OUT="$G/SKATEVITA"
WANT=quick; [ -z "${QUICK:-}" ] && WANT=full
# A finished bake leaves a stamp: ".complete-full" covers a quick run too. With it, the ISO and the big work files
# are not needed any more.
done_bake=""
[ -f "$OUT/.complete-full" ] && done_bake=1
[ "$WANT" = quick ] && [ -f "$OUT/.complete-quick" ] && done_bake=1
[ "$(cat "$OUT/.dlc-sig" 2>/dev/null || echo none)" = "$DLC_SIG" ] || done_bake=""
# The packs a full bake leaves. A full bake that lacks any of them is not finished, whatever stamp it carries (a pack that
# failed to bake is skipped by "|| true" below, so the stamp alone cannot be trusted).
FULL_PAKS="district_Industrial.pak district_University.pak district_DownTown.pak props.pak living.pak sound.pak ambience.pak trickguide.pak catalog.pak cas.pak"
missing_paks() { local p; for p in $FULL_PAKS; do [ -f "$OUT/$p" ] || printf ' %s' "$p"; done; return 0; }
if [ "$WANT" = full ] && [ -n "$(missing_paks)" ]; then
  if [ -n "$done_bake" ]; then echo "the earlier bake is missing:$(missing_paks): baking again (packs already baked are kept)"; fi
  done_bake=""
fi
# v0.3 unlocks Skate School on the Challenge Map. That list is stored in ui.pak, so an older one is baked again.
if [ ! -f "$OUT/.ui-v03" ]; then rm -f "$OUT/ui.pak"; done_bake=""; fi
convert_all() {
prev_sig="$(cat "$G/prepared/.dlc-sig" 2>/dev/null || echo none)"
if [ -d "$G/prepared" ] && [ "$prev_sig" != "$DLC_SIG" ]; then
  echo "the DLC files changed since the last conversion: converting again (this takes a while)"
  rm -rf "$G/prepared" "$G/ui-screens" "$G/menu-movies-work" "$OUT"
fi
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
echo "$DLC_SIG" > "$G/prepared/.dlc-sig"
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
  INSTALL_ABS="$(cd "$INSTALL" && pwd)"
  (cd ../skate-3-rust-engine && python3 -m tools.asset_pipeline.customiser_setup --game "../game_data/skate3_x360" --assets "$INSTALL_ABS/assets")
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
touch "$OUT/.ui-v03"
bake map_StartPark.pak maps "$INSTALL" "$OUT"
if [ -n "$DLC_DIR" ]; then
  EXTRA_MAPS="$(python3 - "$INSTALL/maps" <<'PY'
import pathlib, sys
known = {"StartPark", "MegaPark", "BlackBoxPark", "IndustrialSkatePark", "DownTownSkatePark", "MaloofMoneyCup",
         "SkateSchool", "Industrial", "University", "DownTown"}
folder = pathlib.Path(sys.argv[1])
print(" ".join(sorted(p.stem for p in folder.glob("*.skate") if p.stem not in known)))
PY
)"
  echo "DLC maps found: ${EXTRA_MAPS:-none}"
  for m in $EXTRA_MAPS; do
    bake "map_$m.pak" maps "$INSTALL" "$OUT" "$m" || echo "(DLC map $m could not be baked and was skipped)"
  done
fi
if [ -z "${QUICK:-}" ]; then
  if [ -f "$OUT/district_Industrial.pak" ] && [ -f "$OUT/district_University.pak" ] && [ -f "$OUT/district_DownTown.pak" ]; then echo "district packs: already baked"; else rm -f "$OUT/district_Industrial.pak" "$OUT/district_University.pak" "$OUT/district_DownTown.pak"; bake district_Industrial.pak district "$INSTALL" "$OUT" || exit 1; fi
  bake props.pak       props      "$INSTALL" "$OUT" || true
  bake living.pak      living     "$INSTALL" "$OUT" || true
  bake sound.pak       audio      "$INSTALL/assets/private/audio" "$OUT" || true
  bake ambience.pak    ambience   "$INSTALL/assets/private/audio" "$OUT" || true
  bake trickguide.pak  trickguide "$INSTALL" "$OUT" || true
  bake catalog.pak     catalog    "$INSTALL" "$OUT" || true
  bake cas.pak         cas        "$INSTALL" "$OUT" || true
fi

  echo "$DLC_SIG" > "$OUT/.dlc-sig"
  if [ "$WANT" = full ] && [ -n "$(missing_paks)" ]; then
    echo
    echo "WARNING: these packs did not bake:$(missing_paks)"
    echo "The port is built without them. Run this again to retry; the temporary files are kept so the retry is quicker."
  else
    touch "$OUT/.complete-$WANT"
  fi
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
command -v cargo-zigbuild >/dev/null || pip_install ziglang cargo-zigbuild
python3 tools/r36s/check_symbols.py || exit 1
# Do not let a binary from an older build make a failed compile look successful.
rm -f portmaster/skate3/skate3.aarch64
if ! RUSTUP_TOOLCHAIN=stable bash tools/r36s/build.sh; then
  echo "ERROR: the R36S binary build failed. Read the compiler errors above; no port was assembled."
  exit 1
fi
[ -f portmaster/skate3/skate3.aarch64 ] || { echo "the binary did not build: send me the last lines above"; exit 1; }

step "7/7 assemble the port folder"
rm -rf "$READY"; mkdir -p "$READY/skate3/skatevita"
cp "portmaster/Skate 3.sh" "$READY/"
cp portmaster/skate3/skate3.aarch64 portmaster/skate3/port.json portmaster/skate3/README.md portmaster/skate3/settings.txt "$READY/skate3/"
cp "$OUT"/*.pak "$OUT"/*.idx "$READY/skate3/skatevita/" 2>/dev/null || cp "$OUT"/* "$READY/skate3/skatevita/"
cat > "$READY/START HERE.txt" <<'TXT'
SKATE 3 ON THE R36S - HOW TO INSTALL

1. Open the ports folder on your SD card (it is called "ports", inside "roms" or "roms2").
2. Copy everything that is in THIS folder into it:
     Skate 3.sh      and      the skate3 folder
   Say yes if it asks to merge folders or replace files.
   (Your button layout and resolution setting are both in  skate3/settings.txt. Keep a copy before updating if you customized them.)
3. Put the SD card back in the console, restart EmulationStation, and start "Skate 3" from the Ports menu.

BUTTONS AND RESOLUTION: open  ports/skate3/settings.txt  in Notepad. The button sections are unchanged; resolution_scale at the bottom accepts 0.25 through 1.0. Lower values render the 3D scene smaller and stretch it to the screen; out-of-range values are clamped. Rendering is uncapped with v-sync off.

If it does not start, send the file  ports/skate3/log.txt  to whoever is helping you.
Your saves and settings live in  ports/skate3/skatevita  - copy that folder somewhere safe before you update.
TXT

if [ -n "$CLEAN" ] && [ ! -f "$OUT/.complete-$WANT" ] && [ ! -f "$OUT/.complete-full" ]; then
  echo
  echo "(the bake is not complete: the temporary files are kept so a retry does not start from zero)"
elif [ -n "$CLEAN" ]; then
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
if command -v wslpath >/dev/null; then
  wslpath -w "$(cd "$READY" && pwd)"
else
  cd "$READY" && pwd
fi
du -sh "$READY"
