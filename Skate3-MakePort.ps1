# Skate 3 R36S port maker: one click from your own Skate 3 ISO to a folder you copy onto the SD card.
# Keep this launcher beside the port source folder. Needs Windows 10 (2004+) or 11.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms

$scriptDir = $PSScriptRoot
$desktopDir = [Environment]::GetFolderPath('Desktop')
$workLogFile = Join-Path ([System.IO.Path]::GetTempPath()) ("Skate3-MakePort-{0}.log" -f $PID)
$dest = $null
$transcriptStarted = $false

try {
    Start-Transcript -Path $workLogFile -Force | Out-Null
    $transcriptStarted = $true
} catch {
    Write-Host "Warning: Could not start transcript at $workLogFile" -ForegroundColor Yellow
}

function Stop-TranscriptSafely {
    if ($script:transcriptStarted) {
        try { Stop-Transcript | Out-Null } catch {}
        $script:transcriptStarted = $false
    }
}

function Save-ErrorLogToDesktop {
    Stop-TranscriptSafely
    if (-not (Test-Path -LiteralPath $script:workLogFile -PathType Leaf)) {
        return $null
    }
    $desktopLog = Join-Path $script:desktopDir 'Skate3-MakePort-error.log'
    Copy-Item -LiteralPath $script:workLogFile -Destination $desktopLog -Force
    return $desktopLog
}

function Save-SuccessLogToOutput {
    param([Parameter(Mandatory = $true)][string]$TargetFolder)
    Stop-TranscriptSafely
    if ((Test-Path -LiteralPath $TargetFolder -PathType Container) -and (Test-Path -LiteralPath $script:workLogFile -PathType Leaf)) {
        Copy-Item -LiteralPath $script:workLogFile -Destination (Join-Path $TargetFolder 'log.txt') -Force
    }
    Remove-Item -LiteralPath $script:workLogFile -Force -ErrorAction SilentlyContinue
}

function Stop-Here($msg) {
    Write-Host ''
    Write-Host $msg -ForegroundColor Yellow
    $savedErrorLog = Save-ErrorLogToDesktop
    if ($savedErrorLog) {
        Write-Host "Error log saved to Desktop: $savedErrorLog" -ForegroundColor Yellow
    }
    exit 1
}

function Ask($text, $title) {
    [System.Windows.Forms.MessageBox]::Show($text, $title, 'YesNo', 'Question') -eq 'Yes'
}

# 1. Windows' Linux layer (WSL) with Ubuntu
if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    Stop-Here 'WSL is not available on this Windows. Update Windows (10 version 2004 or newer, or 11) and run this again.'
}

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$distrosRaw = ((wsl.exe -l -q 2>&1) | Out-String) -replace "`0", ''
$ErrorActionPreference = $prevEap

$distros = $distrosRaw -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | ForEach-Object { $_.Trim() }
$distro = $distros | Where-Object { $_ -like 'Ubuntu*' } | Select-Object -First 1
if (-not $distro) {
    Write-Host 'Installing Ubuntu (the Linux part the converter needs). Windows may ask you to restart.'
    wsl.exe --install -d Ubuntu
    Stop-Here 'Ubuntu is installing. When it finishes (restart if asked, and make a username and password when Ubuntu opens), run this file again.'
}
Write-Host "Using $distro"

# 2. Find the builder source relative to this script folder (no machine-specific paths).
if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    Stop-Here 'Could not find this script folder. Extract the ZIP archive, then run the launcher from inside the extracted folder.'
}

$sourceCandidates = @(
    $scriptDir,
    (Join-Path $scriptDir 'skate-3-vita-main'),
    (Join-Path (Join-Path $scriptDir 'skate-3-r36s-port') 'skate-3-vita-main'),
    (Join-Path $scriptDir 'skate-3-r36s-port')
)
$sourceDir = $null
foreach ($candidate in $sourceCandidates) {
    $probe = Join-Path $candidate 'tools/r36s/make-port.sh'
    if (Test-Path -LiteralPath $probe -PathType Leaf) {
        $sourceDir = $candidate
        break
    }
}
if (-not $sourceDir) {
    Stop-Here 'Builder source missing. Keep this script inside the extracted port folder containing tools/r36s/make-port.sh.'
}

$env:SKATE_SRC = $sourceDir
$env:WSLENV = 'SKATE_SRC/p:SKATE_ISO/p:SKATE_CLEAN:QUICK'

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$homeRaw = ((wsl.exe -d $distro -e bash -lc 'echo $HOME' 2>&1) | Out-String).Trim()
$ErrorActionPreference = $prevEap

$home_ = if ([string]::IsNullOrWhiteSpace($homeRaw) -or ($homeRaw -match 'No such file')) {
    '/home/ubuntu'
} else {
    ($homeRaw -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | Select-Object -Last 1).Trim()
}

Write-Host 'Copying the port source into Ubuntu...'
$setup = @'
set -e
mkdir -p ~/skate/skate_vita
cd ~/skate/skate_vita
tar -C "$SKATE_SRC" --exclude=.git -cf - . | tar -xf -
find . -path ./target -prune -o -type f -name '*.sh' -print0 | xargs -0 -r sed -i 's/\r$//'
chmod +x tools/r36s/*.sh scripts/*.sh 2>/dev/null || true
'@ -replace "`r`n", "`n"

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$setup | wsl.exe -d $distro -e bash -s
$setupExit = $LASTEXITCODE
$ErrorActionPreference = $prevEap
if ($setupExit -ne 0) { Stop-Here 'Could not copy the port source into Ubuntu.' }

# 2b. Check and install required Linux packages and Rust/Cargo automatically
Write-Host 'Checking and installing system & Rust dependencies in Ubuntu...'
$deps = @'
set -e
export DEBIAN_FRONTEND=noninteractive

APT_PKGS="build-essential clang pkg-config curl ca-certificates git unzip p7zip-full python3 libsdl2-dev libgles-dev libgl1-mesa-dev"
echo "[deps] Updating apt package lists..."
sudo apt-get update -y
echo "[deps] Installing required system packages..."
sudo apt-get install -y --no-install-recommends $APT_PKGS

if [ -f "$HOME/.cargo/env" ]; then
  . "$HOME/.cargo/env"
fi

if ! command -v cargo >/dev/null 2>&1 || ! command -v rustc >/dev/null 2>&1; then
  echo "[deps] Rust/Cargo not found. Installing rustup and stable toolchain..."
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile default
  . "$HOME/.cargo/env"
fi

rustup default stable >/dev/null 2>&1 || true

if ! grep -q '\.cargo/env' "$HOME/.bashrc" 2>/dev/null; then
  printf '\n[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"\n' >> "$HOME/.bashrc"
fi

echo "[deps] Verified: $(rustc --version) | $(cargo --version)"
'@ -replace "`r`n", "`n"

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$deps | wsl.exe -d $distro -e bash -s
$depsExit = $LASTEXITCODE
$ErrorActionPreference = $prevEap
if ($depsExit -ne 0) { Stop-Here 'Dependency installation failed. Check the error log on your Desktop.' }

# 3. Pick the ISO and the options
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = 'Select your own Skate 3 ISO (Xbox 360 disc image)'
$dlg.Filter = 'ISO files (*.iso)|*.iso'
$dlg.InitialDirectory = [Environment]::GetFolderPath('MyDocuments')
if ($dlg.ShowDialog() -ne 'OK') { Stop-Here 'No ISO chosen.' }

$quick = Ask "Make the QUICK test version?`n`nYes = fast, enough to try the game`nNo = the full game (a lot longer)" 'Skate 3 port'
$clean = Ask "Free up disk space afterwards?`n`nThis deletes the big temporary files (tens of GB). Your finished game files are kept." 'Skate 3 port'

$dlcFolder = ''
if (Ask "Do you have Skate 3 DLC packages (extra maps) to include?`n`nYes = pick the folder that holds them. The original Xbox 360 files work; Xenia content that was already unpacked does not.`nNo = skip (a folder called Skate_3_DLC... next to your ISO is still found automatically)." 'Skate 3 port') {
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = 'Choose the folder that holds your Skate 3 DLC packages'
    $fb.SelectedPath = [System.IO.Path]::GetDirectoryName($dlg.FileName)
    if ($fb.ShowDialog() -eq 'OK') { $dlcFolder = $fb.SelectedPath }
}

$outputDialog = New-Object System.Windows.Forms.FolderBrowserDialog
$outputDialog.Description = 'Choose where to save the finished build. A "Skate 3 Port" folder will be created inside your selection.'
$outputDialog.ShowNewFolderButton = $true
$outputDialog.SelectedPath = $desktopDir
if ($outputDialog.ShowDialog() -ne 'OK') { Stop-Here 'No output folder chosen. The build has not started.' }

$dest = Join-Path $outputDialog.SelectedPath 'Skate 3 Port'
$replaceDestination = $false
if (Test-Path -LiteralPath $dest) {
    $replaceDestination = Ask "A Skate 3 Port folder already exists here:`n`n$dest`n`nReplace it only after the new build finishes?" 'Skate 3 port'
    if (-not $replaceDestination) { Stop-Here 'Existing output kept. Run again and choose another location.' }
}

$env:SKATE_ISO = $dlg.FileName
$env:SKATE_CLEAN = $(if ($clean) { '1' } else { '' })
$env:QUICK = $(if ($quick) { '1' } else { '' })
$env:SKATE_DLC = $dlcFolder
$env:WSLENV = $(if ($dlcFolder) { 'SKATE_SRC/p:SKATE_ISO/p:SKATE_DLC/p:SKATE_CLEAN:QUICK' } else { 'SKATE_SRC/p:SKATE_ISO/p:SKATE_CLEAN:QUICK' })

# 4. Run the converter and the build
Write-Host 'Working. Leave this window open; it can take a long time.'

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
wsl.exe -d $distro -e bash -lc '[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"; cd ~/skate/skate_vita && bash tools/r36s/make-port.sh'
$buildExit = $LASTEXITCODE
$ErrorActionPreference = $prevEap
if ($buildExit -ne 0) { Stop-Here 'It stopped with an error. Check the error log on your Desktop, then run this file again to continue.' }

# 5. Copy the finished build to the selected location and include log.txt inside it
$ready = "\\wsl.localhost\$distro" + ($home_ -replace '/', '\') + '\skate\Skate3_port_ready'
if (-not (Test-Path -LiteralPath $ready -PathType Container)) { Stop-Here "The finished port folder was not found in Ubuntu: $ready" }
if (Test-Path -LiteralPath $dest) {
    if (-not $replaceDestination) { Stop-Here "The destination appeared during the build, so I left it untouched: $dest" }
    Remove-Item -LiteralPath $dest -Recurse -Force
}
Copy-Item -LiteralPath $ready -Destination $dest -Recurse
Save-SuccessLogToOutput -TargetFolder $dest

Write-Host ''
Write-Host "Done. Your port folder is here: $dest" -ForegroundColor Green
Write-Host "Build log included at: $(Join-Path $dest 'log.txt')" -ForegroundColor Green
Write-Host 'Opening the folder now. Copy START HERE.txt for the last step.'
Start-Process -FilePath explorer.exe -ArgumentList ('"{0}"' -f $dest)