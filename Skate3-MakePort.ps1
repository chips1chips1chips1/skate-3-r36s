# Skate 3 R36S port maker: one click from your own Skate 3 ISO to a folder you copy onto the SD card.
# Keep this launcher beside the skate-3-r36s-port source folder. Needs Windows 10 (2004+) or 11.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms

function Stop-Here($msg) { Write-Host ''; Write-Host $msg -ForegroundColor Yellow; exit 1 }
function Ask($text, $title) {
    [System.Windows.Forms.MessageBox]::Show($text, $title, 'YesNo', 'Question') -eq 'Yes'
}

# 1. Windows' Linux layer (WSL) with Ubuntu
if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    Stop-Here 'WSL is not available on this Windows. Update Windows (10 version 2004 or newer, or 11) and run this again.'
}
$distros = ((wsl.exe -l -q 2>$null) | Out-String) -replace "`0", '' -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | ForEach-Object { $_.Trim() }
$distro = $distros | Where-Object { $_ -like 'Ubuntu*' } | Select-Object -First 1
if (-not $distro) {
    Write-Host 'Installing Ubuntu (the Linux part the converter needs). Windows may ask you to restart.'
    wsl.exe --install -d Ubuntu
    Stop-Here "Ubuntu is installing. When it finishes (restart if asked, and make a username and password when Ubuntu opens), run this file again."
}
Write-Host "Using $distro"

# 2. Find the builder source in this repository or its bundled folder.
$scriptDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDir)) { Stop-Here 'Could not find this folder. Extract the repository ZIP, then run this batch file from its extracted folder.' }
$sourceCandidates = @(
    $scriptDir,
    (Join-Path (Join-Path $scriptDir 'skate-3-r36s-port') 'skate-3-vita-main'),
    (Join-Path $scriptDir 'skate-3-r36s-port')
)
$sourceDir = $null
foreach ($candidate in $sourceCandidates) {
    $probe = Join-Path $candidate 'tools/r36s/make-port.sh'
    if (Test-Path -LiteralPath $probe -PathType Leaf) { $sourceDir = $candidate; break }
}
if (-not $sourceDir) {
    Stop-Here 'Builder source missing. Keep skate-3-r36s-port beside this launcher, with skate-3-vita-main/tools/r36s/make-port.sh inside it.'
}
$env:SKATE_SRC = $sourceDir
$env:WSLENV = 'SKATE_SRC/p:SKATE_ISO/p:SKATE_CLEAN:QUICK'
$homeRaw = (wsl.exe -d $distro -e bash -lc 'echo $HOME' 2>$null | Out-String).Trim()
$home_ = if ([string]::IsNullOrWhiteSpace($homeRaw)) { '/home/r36s' } else { $homeRaw }

Write-Host 'Copying the port source into Ubuntu...'
$setup = @'
set -e
mkdir -p ~/skate/skate_vita
cd ~/skate/skate_vita
tar -C "$SKATE_SRC" --exclude=.git -cf - . | tar -xf -
find . -path ./target -prune -o -type f -name '*.sh' -print0 | xargs -0 -r sed -i 's/\r$//'
chmod +x tools/r36s/*.sh scripts/*.sh 2>/dev/null || true
'@ -replace "`r`n", "`n"
$setup | wsl.exe -d $distro -e bash -s
if ($LASTEXITCODE -ne 0) { Stop-Here 'Could not copy the port source into Ubuntu.' }

# 3. Pick the ISO and the options
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = 'Select your own Skate 3 ISO (Xbox 360 disc image)'
$dlg.Filter = 'ISO files (*.iso)|*.iso'
if ($dlg.ShowDialog() -ne 'OK') { Stop-Here 'No ISO chosen.' }
$quick = Ask "Make the QUICK test version?`n`nYes = fast, enough to try the game`nNo = the full game (a lot longer)" 'Skate 3 port'
$clean = Ask "Free up disk space afterwards?`n`nThis deletes the big temporary files (tens of GB). Your finished game files are kept." 'Skate 3 port'

$env:SKATE_ISO = $dlg.FileName
$env:SKATE_CLEAN = $(if ($clean) { '1' } else { '' })
$env:QUICK = $(if ($quick) { '1' } else { '' })
$env:WSLENV = 'SKATE_ISO/p:SKATE_CLEAN:QUICK'

# 4. Run the converter and the build (this takes a while; it can be run again if it stops)
Write-Host 'Working. Leave this window open; it can take a long time.'
wsl.exe -d $distro -e bash -lc 'cd ~/skate/skate_vita && bash tools/r36s/make-port.sh'
if ($LASTEXITCODE -ne 0) { Stop-Here 'It stopped with an error. Copy the last lines above and send them to whoever is helping you, then run this file again to continue.' }

# 5. Hand the result over on the Desktop
$ready = "\\wsl.localhost\$distro" + ($home_ -replace '/', '\') + '\skate\Skate3_port_ready'
$dest = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Skate 3 Port'
if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
Copy-Item $ready $dest -Recurse
Write-Host ''
Write-Host "Done. Your port folder is on the Desktop: $dest" -ForegroundColor Green
Write-Host 'Open START HERE.txt inside it for the last step.'
Start-Process explorer.exe $dest
