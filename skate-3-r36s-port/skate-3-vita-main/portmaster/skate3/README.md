# Skate 3 on the R36S (ArkOS, PortMaster layout)

Adapted from [skate-3-vita](https://github.com/irolup/skate-3-vita) (GPL-3.0). **No game data is included**: you
convert your own copy of the game.

## Install

1. Copy `Skate 3.sh` into `roms/ports/` and the `skate3/` folder next to it.
2. Bake the data on a PC as the repository README describes (its Step 5), with the texture switch set so the
   textures use formats the R36S's Mali GPU can read:

   ```
   VITA_BAKE_TEXTURES=r36s target/release/vita-bake ...   # every `$B` line of Step 5
   ```
3. Copy the contents of the resulting `SKATEVITA` folder (all the `.pak` and `.idx` files) into
   `skate3/skatevita/`. The game will not start without `sim.pak` and `anim.pak`; the rest is optional but each
   pack switches on a feature:

   | Pack | Without it |
   |---|---|
   | `map_*.pak`, `district_*.pak` | that park / district is missing |
   | `skater.pak`, `ui.pak` | stock skater / no original HUD and menus |
   | `props.pak`, `living.pak` | no movable objects / no traffic, pedestrians, AI skaters |
   | `sound.pak`, `ambience.pak`, `world.pak` | synthesized sound instead of the game's |
   | `catalog.pak`, `trickguide.pak`, `cas.pak` | no Object Dropper / Trick Guide / customization |

4. Launch **Skate 3** from the Ports menu.

Data baked WITHOUT `VITA_BAKE_TEXTURES=r36s` uses the Vita's DXT textures: the game starts but the textures are
missing or black.

## Controls

| R36S | Action |
|---|---|
| Left / right stick | steer / flick-it tricks |
| A / B / X / Y | push / brake / mongo push, plants / get off the board |
| L2 / R2 | left / right grab (LT / RT) |
| L1 / R1 | LB / RB (modifier, grab the world) |
| Select + L1, Select + R1 | L3, R3 (the bail chord needs LT + RT + L3 + R3) |
| D-pad | D-pad |
| Start | pause menu |
| Hotkey + Start | quit |

Menus: D-pad moves, A chooses, B goes back. The Vita's touch zones and system keyboard do not exist here.

## Notes

- The picture is 16:9 inside the 640x480 screen, with black bars.
- Photos and replay thumbnails (screen read-back) are not available in this build.
- `log.txt` in this folder is rewritten at every launch: send it when reporting a problem.
