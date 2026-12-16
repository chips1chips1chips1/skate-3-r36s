#!/bin/bash
# PORTMASTER: skate3.zip, Skate 3.sh
#
# Skate 3 (R36S / ArkOS build of skate-3-vita, GPL-3.0) - PortMaster launcher.
#
# The port never ships game files. The player bakes their own copy of the game on a PC (see README.md) and
# copies the resulting packs into ports/skate3/skatevita/. Native aarch64 binary, SDL2 + OpenGL ES 2.

# shellcheck disable=SC1090,SC1091,SC2154

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source "$controlfolder/control.txt"
[ -f "$controlfolder/tasksetter" ]          && source "$controlfolder/tasksetter"
[ -f "$controlfolder/device_info.txt" ]     && source "$controlfolder/device_info.txt"
[ -f "$controlfolder/mod_${CFW_NAME}.txt" ] && source "$controlfolder/mod_${CFW_NAME}.txt"

get_controls

GAMEDIR="/$directory/ports/skate3"
BINARY="skate3.aarch64"
cd "$GAMEDIR" || exit 1

: > "$GAMEDIR/log.txt"
exec > >(tee "$GAMEDIR/log.txt") 2>&1

echo "Skate 3 (R36S build) launcher starting"
echo "sys: uname: $(uname -rm 2>/dev/null)"
echo "sys: cfw: ${CFW_NAME:-unknown} device: ${DEVICE_NAME:-unknown} arch: ${DEVICE_ARCH:-unknown}"
echo "sys: mem: $(grep -E '^Mem(Total|Available)' /proc/meminfo 2>/dev/null | tr -s ' \n' ' ')"
echo "sys: glibc: $(ldd --version 2>/dev/null | head -n 1)"

# A message on the device's own screen (the log is not visible there).
CUR_TTY=/dev/tty0
[ -w "$CUR_TTY" ] || CUR_TTY=/dev/tty1
show_screen() {
  $ESUDO chmod 666 "$CUR_TTY" 2>/dev/null
  printf "\033c" > "$CUR_TTY"
  cat > "$CUR_TTY"
  sleep "${1:-10}"
  printf "\033c" > "$CUR_TTY"
}

# The game keeps its packs, settings and saves in ./skatevita.
mkdir -p "$GAMEDIR/skatevita"

missing=""
for pack in sim.pak anim.pak; do
  [ -f "$GAMEDIR/skatevita/$pack" ] || missing="$missing $pack"
done
if [ -n "$missing" ]; then
  echo "Game data check failed: missing in skatevita/:$missing"
  show_screen 15 <<EOS
  Skate 3 - game data not found
  Missing in ports/skate3/skatevita/:
   $missing
  Bake your own game data on a PC and
  copy the packs there. See README.md.
EOS
  pm_finish
  exit 1
fi
echo "sys: packs: $(ls "$GAMEDIR/skatevita" 2>/dev/null | grep -c '\.pak$') .pak files, $(du -sm "$GAMEDIR/skatevita" 2>/dev/null | cut -f1) MB"

$ESUDO chmod +x "$GAMEDIR/$BINARY"

export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH:-aarch64}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"

pm_platform_helper "$GAMEDIR/$BINARY" >/dev/null 2>&1

# gptokeyb only provides Hotkey + Start to quit; the game reads the pad through SDL itself.
$GPTOKEYB "$BINARY" &
"./$BINARY"
echo "game exited with status $?"

pm_finish
