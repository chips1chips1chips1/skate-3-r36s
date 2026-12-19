# Skate 3 for R36S (v0.3)

An unofficial R36S adaptation of [skate-3-vita](https://github.com/irolup/skate-3-vita), itself based on the Skate 3 Rust engine.

This project builds a native R36S version of the port using game data converted from your own Xbox 360 copy of Skate 3. **You must supply your own game ISO.** No game ISOs or copyrighted game data are included.

O arquivo README em português (README.pt-BR.md) também está disponível.

## What's new in v0.3

- **Proper 4:3 presentation:** UI and visual elements have been adjusted to fit the R36S screen, including backgrounds, loading screens, the minimap, and the trick display.
- **Skate School:** Unlocked and available through the Challenge Map.
- **Custom controls:** Improved controller mapping that works more reliably across devices and operating systems.
- **New graphics settings:** Adjustable render resolution, frame cap, smoother motion, texture filtering, shader precision, and texture memory options.
- **Unified settings:** Controls and graphics options now live together in `settings.txt`.
- **Performance and compatibility improvements:** Additional optimizations, bug fixes, and compatibility fixes.
- **Improved builder:** Automatic WSL/Linux dependency and Rust setup, a cleaner interface, and better build error handling.

## Current game status

Free Skate is playable, with the base-game parks and campaign districts available in a successful Full build.

Currently supported:
- Free Skate
- Character customization
- Replay functionality
- Game audio (Full build)
- Skate School
- Optional DLC map conversion

**Not implemented yet:**
- Career/story missions
- Story cutscenes
- Full career progression and unlock system
- Online play

This is an ongoing project. Features and compatibility may change between releases.

## What you need

- Windows 10 (version 2004 or newer) or Windows 11
- Your own Skate 3 Xbox 360 ISO
- An internet connection
- At least 25 GB of free storage space
- An R36S and its SD card

Tested on dArkOSRE.

The builder automatically sets up WSL, Ubuntu, required Linux packages, and Rust when needed. You do not need to manually install Rust or configure the Linux build environment.

## Building the port

1. Download the ZIP for this release.
2. Extract the entire ZIP into a new folder.
3. Double-click `Skate3-MakePort.bat`.
4. If WSL/Ubuntu needs to be installed, allow it to finish. Restart Windows if requested, complete Ubuntu's first-time username/password setup, and run the `.bat` again.
5. Select your Skate 3 ISO when prompted.
6. Choose Quick or Full, whether to remove temporary files, whether to include DLC, and where to save the finished port.
7. Keep the builder window open until it reports that the build is complete.

The builder handles the conversion, compilation, and assembly automatically. If a build stops unexpectedly, run it again; completed steps can be reused.

### Quick vs. Full

**Quick build**
- Intended for a quicker first boot/test.
- Builds the basic game and park content.
- Skips the larger campaign districts and several additional content packs.
- Has a known audio issue that can cause unpleasant noise. This is expected with the reduced build.

**Full build**
- Recommended for normal gameplay.
- Includes the larger campaign districts and additional game assets, including customization and audio content.
- Takes longer and requires more storage.

## Installing on your R36S

When the builder finishes, it opens the output folder.

1. Open the `ports` folder on your SD card. It is usually inside `roms/` or `roms2/`.
2. Copy `Skate 3.sh` and the entire `skate3` folder from the finished output into that `ports` folder.
3. Safely eject the SD card and put it back into your R36S.
4. Restart EmulationStation.
5. Launch **Skate 3** from the Ports menu.

Do not rename or separate the files inside the `skate3` folder.

## Optional DLC maps

You can include your own original Xbox 360 Skate 3 DLC packages.

- The Xbox 360 title ID is `454108E6`.
- Put your DLC packages in a folder whose name begins with `Skate_3_DLC` next to your ISO, or select the folder when prompted by the builder.
- Original Xbox 360 content packages are required. Content already unpacked by Xenia will not work.
- You can add DLC later by running the builder again and selecting the DLC folder.

DLC conversion is optional. You can build and play without it.

## Controls and graphics settings

All configurable controls and graphics options are in:

`ports/skate3/settings.txt`

Open this file with a text editor such as Notepad. Instructions are included inside it.

The file is read when the game starts. Fully exit and restart Skate 3 after changing settings.

### Graphics options

| Setting | Available values | Bundled default |
|--------|--------|--------|
| `resolution_scale` | 0.25–1.0 | 0.85 |
| `fps_cap` | 0–240 | 0 (uncapped) |
| `smooth_time` | 0 or 1 | 1 |
| `texture_filter` | `fast` or `full` | `fast` |
| `shader_precision` | `low` or `full` | `low` |
| `texture_skip_mips` | 0–2 | 1 |

**Render scale:** Lower values render the 3D scene at a smaller resolution and stretch it to the screen. This can improve performance at the cost of image sharpness.

**Frame cap:** `0` leaves rendering uncapped. A positive value sets a target frame-rate cap. A cap does not guarantee that the hardware can maintain that rate.

**Smooth time:** Helps keep motion steadier when frame times fluctuate.

**Texture filtering:** `fast` uses a cheaper filtering mode; `full` prioritizes image quality.

**Shader precision:** `low` uses half-precision colour calculations in the world shaders; `full` uses the higher-precision option.

**Texture mip skipping:** Higher values skip more of the largest texture levels, reducing memory use at the cost of softer textures up close.

The bundled settings are a starting point. Experiment with them individually to find the best balance between performance and visual quality on your device.

If you customize your controls or settings, keep a backup of `settings.txt` before installing a newer version.

## Updating

Before updating, back up:

- `ports/skate3/skatevita/` — saves and game data
- `ports/skate3/settings.txt` — your custom controls and graphics settings

Build the new version and copy its `Skate 3.sh` and `skate3` folder onto your SD card, allowing the existing files to be replaced.

If you experience problems after updating, a clean rebuild may help. The builder's working directory is separate from your finished port and your original ISO.

## Troubleshooting and feedback

If the game fails to launch, send:

`ports/skate3/log.txt`

If the builder fails, send the final lines from the builder window or the `Skate3-MakePort-error.log` file on your Windows Desktop.

Please check logs for your Windows username, PC name, or other personal information before posting them publicly.

Feedback is especially useful for:
- Crashes or freezes
- Missing or broken game assets
- Map-specific performance problems
- Controller mapping issues
- Audio problems
- Graphics settings that improve or worsen performance

## Contributors

A huge thank you to everyone who has helped improve this project!

- **DankMiimer** — [Fix start-up crash: serialize SDL subsystem initialisation](https://github.com/chips1chips1chips1/skate-3-r36s/pull/1), improving startup compatibility and allowing more devices to boot the game.
- **Zealousideal-Show631** — Portuguese translation assistance.

## Legal

This is an unofficial fan project and is not affiliated with, endorsed by, or sponsored by Electronic Arts.

Skate and Skate 3 are trademarks and property of Electronic Arts. You must provide your own legally obtained game files. Do not distribute ISOs, extracted game assets, or finished builds containing copyrighted game data.

See `LICENSE` and `PROVENANCE.md` for licensing information and project credits.
