# Skate 3 for R36S

An unofficial Windows/WSL builder for the R36S running ArkOS, based on [skate-3-vita](https://github.com/irolup/skate-3-vita). It builds device-ready files from your own Skate 3 Xbox 360 ISO. This repository does not include the game or extracted game data.

## Requirements

- Windows 10 version 2004 or newer, or Windows 11
- Your own Skate 3 Xbox 360 ISO
- Internet access and plenty of free disk space (a full build uses tens of GB of temporary space)
- An R36S running ArkOS and its SD card

## Build on Windows

1. On GitHub, choose **Code > Download ZIP**, then extract the downloaded repository into its own folder. Keep all files and folders together. 
2. Double-click `Skate3-MakePort.bat` at the root of the extracted folder.
3. On first use, the launcher may install WSL and Ubuntu. Follow any Windows restart prompt, finish Ubuntu setup, then run the batch file again.
4. Select your own Skate 3 ISO, choose Quick or Full, and choose whether to remove temporary build files. The first build downloads its tools and may ask for your Ubuntu password. Keep the window open; a full build takes a while. If it stops, run the batch file again to continue.
5. When finished, the `Skate 3 Port` folder opens on your Desktop. Copy `Skate 3.sh` and the `skate3` folder into `roms/ports/` (or `roms2/ports/`) on the R36S SD card. Merge/replace if prompted, restart EmulationStation, and launch Skate 3 from Ports.

Quick builds the Start Park for a first try. Full adds the University district, more props and characters, audio, trick guide, and customization. Performance varies by scene and build; no reliable FPS figure is available at this moment.

## Build from WSL manually

From the extracted repository root, run the builder from its source folder:

```bash
cd skate-3-r36s-port/skate-3-vita-main
bash tools/r36s/make-port.sh "/path/to/Skate 3.iso"          # full build
QUICK=1 bash tools/r36s/make-port.sh "/path/to/Skate 3.iso"  # quick test build
bash tools/r36s/make-port.sh "/path/to/Skate 3.iso" --clean  # also remove temporary files
```

The finished folder is `~/skate/Skate3_port_ready`. Copy its contents to the SD card as described above.

## Saves and troubleshooting

Saves and settings are stored in `ports/skate3/skatevita` on the SD card. Back that folder up before replacing an existing build. If the game does not start, include `ports/skate3/log.txt` when asking for help. If the builder stops, share the last lines shown in its window.

## License and project status

This community project is not affiliated with or endorsed by Electronic Arts. Use game data you are entitled to use; do not upload or share ISOs or extracted/generated game data. Source licensing and upstream credits are documented in the included license and provenance files. No project license grants rights to Skate 3 assets.
