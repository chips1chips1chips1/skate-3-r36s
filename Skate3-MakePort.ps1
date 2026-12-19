# Skate 3 R36S port maker: one click from your own Skate 3 ISO to a folder you copy onto the SD card.
# Keep this launcher beside the port source folder. Needs Windows 10 (2004+) or 11.

$ErrorActionPreference = 'Stop'
$utf8Console = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $utf8Console
$OutputEncoding = $utf8Console
Add-Type -AssemblyName System.Windows.Forms

$scriptDir = $PSScriptRoot
$desktopDir = [Environment]::GetFolderPath('Desktop')
$workLogFile = Join-Path ([System.IO.Path]::GetTempPath()) ("Skate3-MakePort-{0}.log" -f $PID)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$dest = $null

try {
    New-Item -ItemType File -Path $workLogFile -Force | Out-Null
} catch {
    Write-Host "Warning: Could not create log file at $workLogFile" -ForegroundColor Yellow
}

function Write-Line {
    param([string]$Text, $Color = $null)
    if ($Color) {
        Write-Host $Text -ForegroundColor $Color -NoNewline
    } else {
        Write-Host $Text -NoNewline
    }
    [Console]::Out.Write("`r`n")
}

function Write-Log {
    param([string]$Message, [ConsoleColor]$Color = [ConsoleColor]::Gray)
    Write-Line $Message $Color
    if ($script:workLogFile) {
        try {
            [IO.File]::AppendAllText($script:workLogFile, ($Message + [Environment]::NewLine), $script:utf8NoBom)
        } catch {}
    }
}

function Append-LogLine {
    param([string]$Line)
    if ($script:workLogFile) {
        try {
            [IO.File]::AppendAllText($script:workLogFile, ($Line + [Environment]::NewLine), $script:utf8NoBom)
        } catch {}
    }
}

function Convert-WslOutputLine {
    param($Item)
    if ($null -eq $Item) { return '' }
    if ($Item -is [System.Management.Automation.ErrorRecord]) {
        $line = [string]$Item.Exception.Message
        if ($line -eq 'System.Management.Automation.RemoteException') { $line = '' }
    } else {
        $line = [string]$Item
    }
    $line = (($line -replace "`0", '') -replace "`r", '')
    $ansiPattern = [regex]::Escape([string][char]27) + '\[[0-?]*[ -/]*[@-~]'
    return ($line -replace $ansiPattern, '')
}

function Is-NoisyWarningLine {
    param([string]$Line)
    if ([string]::IsNullOrWhiteSpace($Line)) { return $false }
    if ($Line -match '^\s*warning(\[[^\]]+\])?:') { return $true }
    if ($Line -match '^\s*-->\s+.*\.(rs|c|cc|cpp|h):\d+:\d+') { return $true }
    if ($Line -match '^\s*=\s*note:\s*`#\[warn\(') { return $true }
    return $false
}

function Invoke-WslScriptLogged {
    param(
        [Parameter(Mandatory = $true)][string]$Distro,
        [Parameter(Mandatory = $true)][string]$ScriptText,
        [string]$User = '',
        [switch]$QuietWarnings,
        [string]$StageName = 'WSL task'
    )

    $normalizedScript = ($ScriptText.TrimStart([char]0xFEFF) -replace "`r`n", "`n")
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($normalizedScript))
    $runner = "tmp=`$(mktemp /tmp/skate3-step.XXXXXX.sh) && printf '%s' '$b64' | base64 -d > `"`$tmp`" && chmod +x `"`$tmp`" && bash `"`$tmp`" < /dev/null; rc=`$?; rm -f `"`$tmp`"; exit `$rc"

    $wslArgs = @('-d', $Distro)
    if (-not [string]::IsNullOrWhiteSpace($User)) {
        $wslArgs += @('-u', $User)
    }
    $wslArgs += @('-e', 'bash', '-lc', $runner)

    $recentLines = New-Object 'System.Collections.Generic.List[string]'
    $keyErrors = New-Object 'System.Collections.Generic.List[string]'
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $code = 1
    $oldEap = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Continue'
        & wsl.exe @wslArgs 2>&1 | ForEach-Object {
            $line = Convert-WslOutputLine -Item $_
            if (-not [string]::IsNullOrWhiteSpace($line)) {
                Append-LogLine $line
                $recentLines.Add($line)
                if ($recentLines.Count -gt 35) { $recentLines.RemoveAt(0) }
                if ($line -match '(?i)\b(error(\[[^\]]+\])?:|undefined symbol:|cannot find -l|No such file or directory|Permission denied|failed to unpack|corrupt|invalid iso|missing required)\b' -and $line -notmatch '^\s*warning(\[[^\]]+\])?:') {
                    if (-not $keyErrors.Contains($line) -and $keyErrors.Count -lt 12) {
                        $keyErrors.Add($line)
                    }
                }
                if (-not ($QuietWarnings -and (Is-NoisyWarningLine $line))) {
                    if ($line -match '(?i)\b(error(\[[^\]]+\])?:|undefined symbol:|cannot find -l|No such file or directory|Permission denied|failed)\b') {
                        Write-Line $line Red
                    } elseif ($line -match '^\s*warning(\[[^\]]+\])?:') {
                        Write-Line $line DarkYellow
                    } else {
                        Write-Line $line
                    }
                }
            }
        }
        $code = $LASTEXITCODE
    } catch {
        $msg = "{0} could not run: {1}" -f $StageName, $_.Exception.ToString()
        Write-Log $msg -Color Red
        Append-LogLine $msg
        $code = 1
    } finally {
        $ErrorActionPreference = $oldEap
        $watch.Stop()
    }

    return [PSCustomObject]@{
        ExitCode  = $code
        KeyErrors = $keyErrors
        TailLines = $recentLines
        Elapsed   = $watch.Elapsed
    }
}

function Save-ErrorLogToDesktop {
    if (-not (Test-Path -LiteralPath $script:workLogFile -PathType Leaf)) { return $null }
    $desktopLog = Join-Path $script:desktopDir 'Skate3-MakePort-error.log'
    Copy-Item -LiteralPath $script:workLogFile -Destination $desktopLog -Force
    return $desktopLog
}

function Save-SuccessLogToOutput {
    param([Parameter(Mandatory = $true)][string]$TargetFolder)
    if ((Test-Path -LiteralPath $TargetFolder -PathType Container) -and (Test-Path -LiteralPath $script:workLogFile -PathType Leaf)) {
        Copy-Item -LiteralPath $script:workLogFile -Destination (Join-Path $TargetFolder 'log.txt') -Force
    }
    Remove-Item -LiteralPath $script:workLogFile -Force -ErrorAction SilentlyContinue
}

function Stop-Here {
    param([string]$Msg, $Result = $null)
    Write-Log ''
    Write-Log $Msg -Color Yellow
    if ($Result -and $Result.KeyErrors -and $Result.KeyErrors.Count -gt 0) {
        Write-Log 'Key errors found:' -Color Red
        foreach ($errLine in $Result.KeyErrors) { Write-Log "  $errLine" -Color Red }
    } elseif ($Result -and $Result.TailLines -and $Result.TailLines.Count -gt 0) {
        Write-Log 'Last lines before stop:' -Color Red
        $startIdx = [Math]::Max(0, $Result.TailLines.Count - 10)
        for ($i = $startIdx; $i -lt $Result.TailLines.Count; $i++) {
            Write-Log "  $($Result.TailLines[$i])" -Color Red
        }
    }
    $savedErrorLog = Save-ErrorLogToDesktop
    if ($savedErrorLog) { Write-Log "Full log saved to Desktop: $savedErrorLog" -Color Yellow }
    exit 1
}

function Ask($text, $title) {
    [System.Windows.Forms.MessageBox]::Show($text, $title, 'YesNo', 'Question') -eq 'Yes'
}

function Get-UbuntuDistroName {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $raw = ((& wsl.exe -l -q 2>&1) | Out-String) -replace "`0", ''
    } finally {
        $ErrorActionPreference = $old
    }
    $list = $raw -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | ForEach-Object { $_.Trim() }
    return ($list | Where-Object { $_ -like 'Ubuntu*' } | Select-Object -First 1)
}

function Get-WslProbe {
    param([string]$Distro)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        # No backslashes in this command: wsl.exe drops them, which turned printf's "\n" into a literal "n" and made the
        # detected home "/home/<user>n" (so the finished folder was never found). echo adds its own newline.
        $bashProbe = 'echo __SKATE_WSL_READY__; id -u; echo "__HOME__:$HOME"'
        $out = @(& wsl.exe -d $Distro -e bash -lc $bashProbe 2>&1)
        $exitCode = $LASTEXITCODE
        $text = ($out | ForEach-Object { (Convert-WslOutputLine -Item $_) }) -join [Environment]::NewLine
        return [PSCustomObject]@{ ExitCode = $exitCode; Text = $text }
    } catch {
        return [PSCustomObject]@{ ExitCode = 1; Text = $_.Exception.Message }
    } finally {
        $ErrorActionPreference = $old
    }
}

function Complete-FirstRun {
    param([string]$DistroName, [System.Diagnostics.Process]$InstallerProcess)
    try { & wsl.exe --terminate $DistroName 2>&1 | Out-Null } catch {}
    if ($InstallerProcess -and -not $InstallerProcess.HasExited) {
        try { $InstallerProcess.WaitForExit(5000) | Out-Null } catch {}
    }
    Write-Log ''
    Write-Log '[SETUP 1/3] Ubuntu first-time setup completed.' -Color Green
    Write-Log 'CLOSE THIS WINDOW, THEN DOUBLE-CLICK Skate3-MakePort.bat AGAIN TO CONTINUE.' -Color Yellow
    exit 0
}

Write-Log "Skate3-MakePort started: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"

Write-Log '[SETUP 1/3] Checking WSL and Ubuntu...' -Color Cyan
$setupWatch = [Diagnostics.Stopwatch]::StartNew()
if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    Stop-Here -Msg 'WSL is not available on this Windows. Update Windows (10 version 2004 or newer, or 11) and run this again.'
}

$distro = Get-UbuntuDistroName
if (-not $distro) {
    Write-Log 'Ubuntu is not installed yet. Starting the Windows Ubuntu installer...' -Color Yellow
    Write-Log 'Complete the Linux username/password prompts in the Ubuntu window.' -Color DarkGray
    Write-Log 'Approve any Windows permission prompt if one appears, and complete the Ubuntu username/password setup if it opens.' -Color DarkGray
    try {
        $ubuntuInstaller = Start-Process -FilePath 'wsl.exe' -ArgumentList '--install', '-d', 'Ubuntu' -PassThru
    } catch {
        Stop-Here -Msg ("Could not start the Ubuntu installer: {0}" -f $_.Exception.Message)
    }

    $deadline = [DateTime]::UtcNow.AddMinutes(15)
    $ready = $false
    while ([DateTime]::UtcNow -lt $deadline) {
        Start-Sleep -Seconds 2
        $currentDistro = Get-UbuntuDistroName
        if ($currentDistro) {
            $probe = Get-WslProbe -Distro $currentDistro
            if ($probe.ExitCode -eq 0 -and $probe.Text -match '__SKATE_WSL_READY__') {
                $ready = $true
                $distro = $currentDistro
                break
            }
        }
        if ($ubuntuInstaller -and $ubuntuInstaller.HasExited) {
            $currentDistro = Get-UbuntuDistroName
            if ($currentDistro) {
                $probe = Get-WslProbe -Distro $currentDistro
                if ($probe.ExitCode -eq 0 -and $probe.Text -match '__SKATE_WSL_READY__') {
                    $ready = $true
                    $distro = $currentDistro
                    break
                }
            }
            break
        }
    }

    if ($ready) {
        Complete-FirstRun -DistroName $distro -InstallerProcess $ubuntuInstaller
    }

    $distro = Get-UbuntuDistroName
    if (-not $distro) {
        Stop-Here -Msg 'Ubuntu installation is still finishing or requires a Windows restart. Restart Windows if asked, complete Ubuntu username/password setup, and run Skate3-MakePort.bat again.'
    }
}

$setupWatch.Stop()
Write-Log ("[SETUP 1/3] WSL distro detected: {0} ({1})" -f $distro, $setupWatch.Elapsed.ToString('m\:ss')) -Color Green
Write-Log 'Checking that Ubuntu has completed its first-time setup...'

$probe = Get-WslProbe -Distro $distro
if ($probe.ExitCode -ne 0 -or $probe.Text -notmatch '__SKATE_WSL_READY__') {
    Write-Log 'Ubuntu is registered but has not completed its first-time setup.' -Color Yellow
    Write-Log 'Ubuntu has not completed its first-time Linux username/password setup yet.' -Color Yellow
    Write-Log 'Opening Ubuntu now. Create your Linux username and password in the new window, then close it (or type exit).' -Color Yellow
    try {
        $ubuntuFirstRun = Start-Process -FilePath 'wsl.exe' -ArgumentList '-d', $distro -PassThru
    } catch {
        Stop-Here -Msg ("Could not open Ubuntu for first-time setup: {0}" -f $_.Exception.Message)
    }

    $deadline = [DateTime]::UtcNow.AddMinutes(15)
    $ready = $false
    while ([DateTime]::UtcNow -lt $deadline) {
        Start-Sleep -Seconds 2
        $probe = Get-WslProbe -Distro $distro
        if ($probe.ExitCode -eq 0 -and $probe.Text -match '__SKATE_WSL_READY__') {
            $ready = $true
            break
        }
        if ($ubuntuFirstRun -and $ubuntuFirstRun.HasExited) {
            $probe = Get-WslProbe -Distro $distro
            if ($probe.ExitCode -eq 0 -and $probe.Text -match '__SKATE_WSL_READY__') {
                $ready = $true
            }
            break
        }
    }

    if (-not $ready) {
        Stop-Here -Msg 'Ubuntu first-time setup is not complete yet. Finish setting up your Ubuntu username/password, then double-click Skate3-MakePort.bat again.'
    }
    Complete-FirstRun -DistroName $distro -InstallerProcess $ubuntuFirstRun
}

$homeLine = ($probe.Text -split "`r?`n" | Where-Object { $_ -match '^__HOME__:/.+' } | Select-Object -First 1)
$home_ = if ($homeLine) { ($homeLine -replace '^__HOME__:', '').Trim() } else { '' }
if ([string]::IsNullOrWhiteSpace($home_)) {
    Stop-Here -Msg 'Ubuntu started, but its home directory could not be detected.'
}
Write-Log ("[SETUP 1/3] Ubuntu initialized successfully (home: {0})." -f $home_) -Color Green

if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    Stop-Here -Msg 'Could not find this script folder. Extract the ZIP archive, then run the launcher from inside the extracted folder.'
}
$sourceCandidates = @(
    $scriptDir,
    (Join-Path $scriptDir 'skate-3-vita-main'),
    (Join-Path (Join-Path $scriptDir 'skate-3-r36s-port') 'skate-3-vita-main'),
    (Join-Path $scriptDir 'skate-3-r36s-port')
)
$sourceDir = $null
foreach ($candidate in $sourceCandidates) {
    if (Test-Path -LiteralPath (Join-Path $candidate 'tools/r36s/make-port.sh') -PathType Leaf) {
        $sourceDir = $candidate
        break
    }
}
if (-not $sourceDir) {
    Stop-Here -Msg 'Builder source missing. Keep this script inside the extracted port folder containing tools/r36s/make-port.sh.'
}

$env:SKATE_SRC = $sourceDir
$env:WSLENV = 'SKATE_SRC/p:SKATE_ISO/p:SKATE_CLEAN:QUICK'

Write-Log '[SETUP] Starting the WSL source-copy command...' -Color DarkGray
Write-Log 'Copying the port source into Ubuntu...'
$setup = @'
set -euo pipefail
if [ -z "${SKATE_SRC:-}" ]; then
    echo 'ERROR: SKATE_SRC was not passed from Windows into WSL.' >&2
    exit 21
fi
if [ ! -f "$SKATE_SRC/tools/r36s/make-port.sh" ]; then
    echo "ERROR: Builder entry point not found at: $SKATE_SRC/tools/r36s/make-port.sh" >&2
    echo "SKATE_SRC=$SKATE_SRC" >&2
    exit 22
fi
printf 'Copying source from: %s\n' "$SKATE_SRC"
mkdir -p ~/skate/skate_vita
cd ~/skate/skate_vita
tar -C "$SKATE_SRC" --exclude=.git -cf - . < /dev/null | tar -xf -
find . -path ./target -prune -o -type f -name '*.sh' -print0 | xargs -0 -r sed -i 's/\r$//'
chmod +x tools/r36s/*.sh scripts/*.sh 2>/dev/null || true
echo '[setup] Source copy complete.'
'@

$copyRes = Invoke-WslScriptLogged -Distro $distro -ScriptText $setup -StageName 'WSL source copy'
if ($copyRes.ExitCode -ne 0) {
    Stop-Here -Msg ("Could not copy or extract the port source into Ubuntu (exit code {0}). Check the error log on your Desktop." -f $copyRes.ExitCode) -Result $copyRes
}
Write-Log ("Port source copied successfully ({0})." -f $copyRes.Elapsed.ToString('m\:ss')) -Color Green

Write-Log '[SETUP 2/3] Checking and installing Linux system packages...' -Color Cyan
$apt = @'
set -e
export DEBIAN_FRONTEND=noninteractive
rm -f /etc/apt/sources.list.d/universe-fallback.list
python3 - <<'PYEOF'
import glob, re
for path in sorted(glob.glob('/etc/apt/sources.list.d/*.sources')):
    with open(path, 'r', encoding='utf-8') as f: lines = f.readlines()
    out = []; in_comp = False
    for line in lines:
        if re.match(r'^Components:\s*', line, re.IGNORECASE):
            in_comp = True
            tokens = line.rstrip('\r\n').split()
            if 'universe' not in tokens[1:]: line = line.rstrip('\r\n') + ' universe\n'
            out.append(line)
        elif in_comp and re.match(r'^[ \t]+', line):
            if 'universe' not in line.split(): line = line.rstrip('\r\n') + ' universe\n'
            out.append(line)
        else:
            in_comp = False; out.append(line)
    with open(path, 'w', encoding='utf-8') as f: f.writelines(out)
PYEOF
[ -f /etc/apt/sources.list ] && sed -i -E '/^[[:space:]]*deb[[:space:]]/ { /\buniverse\b/! s/$/ universe/ }' /etc/apt/sources.list
echo "[deps] Updating apt package lists..."
apt-get update -y
SEVENZIP_PKG="p7zip-full"
apt-cache policy p7zip-full 2>/dev/null | grep -q 'Candidate:[[:space:]]*[0-9A-Za-z]' || SEVENZIP_PKG="7zip"
echo "[deps] Installing required system packages..."
apt-get install -y --no-install-recommends build-essential clang cmake pkg-config curl ca-certificates git unzip zip "$SEVENZIP_PKG" python3 python3-pip python3-numpy python3-pil libsdl2-dev libgles-dev
apt-get install -y --no-install-recommends libgl-dev 2>/dev/null || apt-get install -y --no-install-recommends libgl1-mesa-dev 2>/dev/null || true
apt-get install -y --no-install-recommends binutils-aarch64-linux-gnu 2>/dev/null || true
'@

$aptRes = Invoke-WslScriptLogged -Distro $distro -User 'root' -ScriptText $apt -StageName 'Linux package setup'
if ($aptRes.ExitCode -ne 0) {
    Stop-Here -Msg 'Installing the Linux packages failed. Check the error log on your Desktop.' -Result $aptRes
}
Write-Log ("[SETUP 2/3] Linux packages ready ({0})." -f $aptRes.Elapsed.ToString('m\:ss')) -Color Green

$deps = @'
set -e
if [ -f "$HOME/.cargo/env" ]; then . "$HOME/.cargo/env"; fi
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
'@

Write-Log '[SETUP 3/3] Checking Rust and Cargo...' -Color Cyan
$depsRes = Invoke-WslScriptLogged -Distro $distro -ScriptText $deps -StageName 'Rust setup'
if ($depsRes.ExitCode -ne 0) {
    Stop-Here -Msg 'Rust/Cargo dependency setup failed. Check the error log on your Desktop.' -Result $depsRes
}
Write-Log ("[SETUP 3/3] Rust/Cargo ready ({0})." -f $depsRes.Elapsed.ToString('m\:ss')) -Color Green
Write-Log '[READY] All setup dependencies are installed. Starting the build options...' -Color Green

$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = 'Select your own Skate 3 ISO (Xbox 360 disc image)'
$dlg.Filter = 'ISO files (*.iso)|*.iso'
$dlg.InitialDirectory = [Environment]::GetFolderPath('MyDocuments')
if ($dlg.ShowDialog() -ne 'OK') { Stop-Here -Msg 'No ISO chosen.' }

$quick = Ask "Make the QUICK test version?`n`nYes = fast, enough to try the game`nNo = the full game (a lot longer)" 'Skate 3 port'
$clean = Ask "Free up disk space afterwards?`n`nThis deletes the big temporary files (tens of GB). Your finished game files are kept." 'Skate 3 port'

$dlcFolder = ''
if (Ask "Do you have Skate 3 DLC packages (extra maps) to include?`n`nYes = pick the folder that holds them. The original Xbox 360 files work; Xenia content that was already unpacked does not.`nNo = skip (a folder called Skate_3_DLC... next to your ISO is still found automatically)." 'Skate 3 port') {
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = 'Choose the folder that holds your Skate 3 DLC packages'
    $fb.SelectedPath = [IO.Path]::GetDirectoryName($dlg.FileName)
    if ($fb.ShowDialog() -eq 'OK') { $dlcFolder = $fb.SelectedPath }
}

$outputDialog = New-Object System.Windows.Forms.FolderBrowserDialog
$outputDialog.Description = 'Choose where to save the finished build. A "Skate 3 Port" folder will be created inside your selection.'
$outputDialog.ShowNewFolderButton = $true
$outputDialog.SelectedPath = $desktopDir
if ($outputDialog.ShowDialog() -ne 'OK') { Stop-Here -Msg 'No output folder chosen. The build has not started.' }

$dest = [System.IO.Path]::GetFullPath((Join-Path $outputDialog.SelectedPath 'Skate 3 Port'))
$replaceDestination = $false
if (Test-Path -LiteralPath $dest) {
    $replaceDestination = Ask "A Skate 3 Port folder already exists here:`n`n$dest`n`nReplace it only after the new build finishes?" 'Skate 3 port'
    if (-not $replaceDestination) { Stop-Here -Msg 'Existing output kept. Run again and choose another location.' }
}

$env:SKATE_ISO = $dlg.FileName
$env:SKATE_CLEAN = $(if ($clean) { '1' } else { '' })
$env:QUICK = $(if ($quick) { '1' } else { '' })
$env:SKATE_DLC = $dlcFolder
$env:WSLENV = $(if ($dlcFolder) { 'SKATE_SRC/p:SKATE_ISO/p:SKATE_DLC/p:SKATE_CLEAN:QUICK' } else { 'SKATE_SRC/p:SKATE_ISO/p:SKATE_CLEAN:QUICK' })

Write-Log '[1/7] Preparing tools and environment...' -Color Cyan
Write-Log 'Working. Leave this window open; it can take a long time.'

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$recentLines = New-Object 'System.Collections.Generic.List[string]'
$keyErrors = New-Object 'System.Collections.Generic.List[string]'
$script:lastShownStage = 1
$script:compilingCount = 0

try {
    $buildCmd = '[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"; cd ~/skate/skate_vita && CARGO_TERM_COLOR=never CARGO_TERM_PROGRESS_WHEN=never TERM=dumb bash -o pipefail -c "tools/r36s/make-port.sh" < /dev/null 2>&1'
    & wsl.exe -d $distro -e bash -lc $buildCmd 2>&1 | ForEach-Object {
        $line = Convert-WslOutputLine -Item $_
        Append-LogLine $line
        $recentLines.Add($line)
        if ($recentLines.Count -gt 35) { $recentLines.RemoveAt(0) }

        if ($line -match '(?i)\b(error(\[[^\]]+\])?:|undefined symbol:|cannot find -l|No such file or directory|Permission denied|failed to unpack|corrupt|invalid iso|missing required)\b') {
            if ($line -notmatch '^\s*warning(\[[^\]]+\])?:' -and -not $keyErrors.Contains($line) -and $keyErrors.Count -lt 12) {
                $keyErrors.Add($line)
            }
        }

        if ($line -match '===\s*1/7\b' -and $script:lastShownStage -lt 1) {
            $script:lastShownStage = 1; Write-Log '[1/7] Tools ready...' -Color Cyan
        } elseif ($line -match '===\s*DLC maps\b' -and $script:lastShownStage -lt 2) {
            $script:lastShownStage = 2; Write-Log '[2/7] Checking DLC maps...' -Color Cyan
        } elseif ($line -match '===\s*2-5/7\s+conversion\b' -and $script:lastShownStage -lt 3) {
            $script:lastShownStage = 3; Write-Log '[3/7] Converting & baking packs...' -Color Cyan
        } elseif ($line -match '===\s*6/7\s+build the game binary\b' -and $script:lastShownStage -lt 5) {
            $script:lastShownStage = 5; Write-Log '[5/7] Compiling Rust crates & linking binary...' -Color Cyan
        } elseif ($line -match '===\s*7/7\s+assemble the port folder\b' -and $script:lastShownStage -lt 6) {
            $script:lastShownStage = 6; Write-Log '[6/7] Assembling port folder...' -Color Cyan
        } elseif ($line -match '===\s*cleaning up temporary files\b' -and $script:lastShownStage -lt 7) {
            $script:lastShownStage = 7; Write-Log '[7/7] Cleaning up temporary files...' -Color Cyan
        }

        if ($line -match '^\s*Compiling\s+([^\s]+)\s+v([^\s]+)') {
            $script:compilingCount++
            if (($script:compilingCount % 10) -eq 1) {
                Write-Log ("  ...compiling {0} v{1} (#{2})" -f $Matches[1], $Matches[2], $script:compilingCount) -Color DarkGray
            }
            return
        }

        if (Is-NoisyWarningLine -Line $line) { return }

        if ($line -match '(?i)\b(error(\[[^\]]+\])?:|undefined symbol:|cannot find -l|No such file or directory|Permission denied)\b') {
            Write-Line $line Red
        } elseif ($line -match '^\s*warning(\[[^\]]+\])?:') {
            Write-Line $line DarkYellow
        } else {
            Write-Line $line
        }
    }
    $code = $LASTEXITCODE
} catch {
    $code = 1
    $failure = "Build process could not run: $($_.Exception.ToString())"
    Write-Log $failure -Color Red
    Append-LogLine $failure
} finally {
    $ErrorActionPreference = $prevEap
}

$buildRes = [PSCustomObject]@{ ExitCode = $code; KeyErrors = $keyErrors; TailLines = $recentLines }
if ($buildRes.ExitCode -ne 0) {
    Stop-Here -Msg 'Build stopped with an error. Check the error log on your Desktop, then run this file again to continue.' -Result $buildRes
}

$ready = "\\wsl.localhost\$distro" + ($home_ -replace '/', '\') + '\skate\Skate3_port_ready'
if (-not (Test-Path -LiteralPath $ready -PathType Container)) {
    # Ask Ubuntu itself where the folder is, in case the home path read earlier was wrong.
    $askedPath = $null
    try {
        $askedPath = @(& wsl.exe -d $distro -e bash -lc 'wslpath -w "$HOME/skate/Skate3_port_ready"' 2>$null) |
            ForEach-Object { (Convert-WslOutputLine -Item $_).Trim() } |
            Where-Object { $_ -match '^(\\\\|[A-Za-z]:\\)' } |
            Select-Object -First 1
    } catch { $askedPath = $null }
    if ($askedPath -and (Test-Path -LiteralPath $askedPath -PathType Container)) { $ready = $askedPath }
}
if (-not (Test-Path -LiteralPath $ready -PathType Container)) {
    Stop-Here -Msg "The finished port folder was not found in Ubuntu: $ready"
}

$keptSettings = $null
$keptResolutionScale = $null
if (Test-Path -LiteralPath $dest) {
    if (-not $replaceDestination) {
        Stop-Here -Msg "The destination appeared during the build, so I left it untouched: $dest"
    }
    $oldSettings = Join-Path $dest 'skate3\settings.txt'
    $oldSettingsText = if (Test-Path -LiteralPath $oldSettings) { [IO.File]::ReadAllText($oldSettings) } else { '' }
    if ($oldSettingsText -match '(?im)^\s*\[(gameplay|menu)\]\s*$') {
        $keptSettings = [IO.File]::ReadAllBytes($oldSettings)
    } elseif ($oldSettingsText -match '(?im)^\s*resolution_scale\s*=\s*([^\r\n#]+)') {
        $keptResolutionScale = $Matches[1].Trim()
    }
    Remove-Item -LiteralPath $dest -Recurse -Force
}

Copy-Item -LiteralPath $ready -Destination $dest -Recurse
if (-not (Test-Path -LiteralPath $dest -PathType Container)) {
    Stop-Here -Msg "Failed to copy the finished build to: $dest"
}

if ($keptSettings) {
    [IO.File]::WriteAllBytes((Join-Path $dest 'skate3\settings.txt'), $keptSettings)
} elseif ($keptResolutionScale) {
    $newSettingsPath = Join-Path $dest 'skate3\settings.txt'
    $newSettingsText = [IO.File]::ReadAllText($newSettingsPath)
    $newSettingsText = [regex]::Replace($newSettingsText, '(?im)^resolution_scale\s*=\s*[^\r\n#]*', "resolution_scale = $keptResolutionScale")
    [IO.File]::WriteAllText($newSettingsPath, $newSettingsText, [Text.UTF8Encoding]::new($false))
}

Save-SuccessLogToOutput -TargetFolder $dest
Write-Log ''
Write-Log "Done. Your port folder is here: $dest" -Color Green
Write-Log "Build log included at: $(Join-Path $dest 'log.txt')" -Color Green
Write-Log 'Opening the folder now. Copy START HERE.txt for the last step.'
Start-Process -FilePath explorer.exe -ArgumentList ('"{0}"' -f $dest)