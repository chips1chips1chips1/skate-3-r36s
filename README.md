# Skate 3 for R36S (v0.2)

An unofficial Windows/WSL builder for Skate 3 on the R36S, based on [skate-3-vita](https://github.com/irolup/skate-3-vita). You supply your own Skate 3 Xbox 360 ISO. No game files or game data are included.

## What's new in v0.2

* Optional DLC maps, listed in the Challenge Map and under Parks
* The character creator has everything unlocked
* Some UI Fixes
* Custom Controls!

## What you need

* Windows 10 (version 2004 or newer) or Windows 11
* Your own Skate 3 Xbox 360 ISO
* An internet connection and 25gb+ of free space
* An R36S and its SD card (tested on dArkOSRE)

## Build

1. Download the ZIP for this version and extract all of it into a new folder.
2. Double-click `Skate3-MakePort.bat`.
3. If it installs WSL/Ubuntu, restart if asked, create your Ubuntu username and password, then run the `.bat` again.
4. Pick your ISO, Quick or Full, whether to delete temporary files, your DLC folder (optional) and where to save.
5. Keep the window open until it says Done. If it stops, run it again to continue.

Quick builds the Start Park for a first try. Full adds more of the game, including more areas, characters and audio.

Note for Quick builds: the sound is broken and makes a bad noise. This is expected, not a bug. Do a Full build to get proper audio.

## Install

Copy `Skate 3.sh` and the `skate3` folder from `Skate 3 Port` into `roms/ports/` (or `roms2/ports/`) on your SD card. Restart EmulationStation and launch Skate 3 from Ports.

## DLC maps (optional)

Use your own original Xbox 360 DLC packages (title ID `454108E6`). Put them in a folder whose name starts with `Skate\_3\_DLC` next to your ISO, or pick the folder when asked. Content already unpacked by Xenia will not work. To add DLC later, run the builder again.

## Controls

Edit `ports/skate3/controls.txt` in Notepad. Instructions are included at the top of the file. If you customize it, save a copy before updating so you can keep your layout.

## Updating or going back a version

1. Back up `ports/skate3/skatevita` (saves and settings) from the SD card.
2. Clear the builder's work folder so files from another version can't get mixed in. In PowerShell:

```powershell
   wsl -d Ubuntu -e bash -lc "rm -rf \\\~/skate"
   ```

3. Download the version you want from the Releases page and build it.

## Help

If the game won't start, send `ports/skate3/log.txt`. If the builder stops, send the last lines in its window or `Skate3-MakePort-error.log` from your Desktop. Check logs for your PC name and username before posting them publicly.

## Legal

This project is not affiliated with or endorsed by Electronic Arts. Do not share ISOs or game data, including your finished build. See `LICENSE` and the source folder's `PROVENANCE.md` for licensing and credits.

