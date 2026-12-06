param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$BootImage,
    [Parameter(Mandatory = $true)][string]$DoomImage,
    [ValidateRange(30, 1800)][int]$TimeoutPerRun = 300
)

$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$Patch = Join-Path $Root 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286'
$Diag = Join-Path $Patch ('diagnostics\doom-timedemo-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$Exe = (Resolve-Path -LiteralPath $Exe).Path
New-Item -ItemType Directory -Path $Diag | Out-Null
Write-Host "Diagnostics: $Diag"
Copy-Item -LiteralPath $BootImage -Destination (Join-Path $Diag 'boot.hdd')
Copy-Item -LiteralPath $DoomImage -Destination (Join-Path $Diag 'games.hdd')
$LinuxDir = & wsl --exec wslpath -a -u $Diag
if ($LASTEXITCODE -ne 0) { throw 'WSL path conversion failed' }

# This fixture is the FreeDOS boot HDD (partition starts at LBA 63).
# Normalize the DOS batch to CRLF regardless of the host checkout settings.
$BootDisk = "$LinuxDir/boot.hdd@@32256"
$Batch = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'doom_timedemo.bat'))
[IO.File]::WriteAllText((Join-Path $Diag 'FDAUTO.BAT'), ($Batch -replace '\r?\n', "`r`n"), [Text.Encoding]::ASCII)
& wsl --exec mcopy -o -i $BootDisk "$LinuxDir/FDAUTO.BAT" '::/FDAUTO.BAT'
if ($LASTEXITCODE -ne 0) { throw 'Could not install test batch on cloned boot disk' }

$Command = Join-Path $Diag 'command.txt'
$Response = Join-Path $Diag 'response.txt'
$Log = Join-Path $Diag 'pico_286.log'
$Process = $null

function Invoke-Debug([string]$Request) {
    if (Test-Path -LiteralPath $Response) { Remove-Item -LiteralPath $Response }
    [IO.File]::WriteAllText("$Command.tmp", $Request, [Text.Encoding]::ASCII)
    Move-Item -LiteralPath "$Command.tmp" -Destination $Command -Force
    $Deadline = (Get-Date).AddSeconds(10)
    while (!(Test-Path -LiteralPath $Response)) {
        if ($Process.HasExited) { throw "Emulator exited: $($Process.ExitCode)" }
        if ((Get-Date) -gt $Deadline) { throw "Debug response timed out: $Request" }
        Start-Sleep -Milliseconds 100
    }
    $Reply = [IO.File]::ReadAllText($Response)
    if ($Reply -notmatch '^ok ') { throw $Reply }
    return $Reply
}

function Read-DosScreen([int]$Run, [string]$Regs) {
    # Capture only the displayed 80x25 text page. VGA text interleaves
    # character and attribute bytes, and the cursor can scroll the page.
    if ($Regs -notmatch 'vram_offset=([0-9A-F]{8})') { throw 'Missing video start address' }
    $Start = [Convert]::ToUInt32($Matches[1], 16) * 2
    $File = "text-$Run.bin"
    $null = Invoke-Debug "mem 0xB8000 32768 $File"
    $Bytes = [IO.File]::ReadAllBytes((Join-Path $Diag $File))
    $Builder = New-Object Text.StringBuilder
    for ($Row = 0; $Row -lt 25; $Row++) {
        for ($Col = 0; $Col -lt 80; $Col++) {
            $Index = ($Start + ($Row * 80 + $Col) * 2) -band 0x7fff
            $null = $Builder.Append([char]$Bytes[$Index])
        }
        $null = $Builder.AppendLine()
    }
    return $Builder.ToString()
}

function Wait-DoomReturn([int]$Run) {
    $Deadline = (Get-Date).AddSeconds($TimeoutPerRun)
    $SawGraphics = $false
    while ((Get-Date) -lt $Deadline) {
        $Regs = Invoke-Debug 'regs'
        if (!$SawGraphics -and $Regs -match '\bpm=1 vm86=0\b.*\bvideomode=13\b') {
            $Frame = "doom-$Run.rgb565"
            $null = Invoke-Debug "screen $Frame"
            $Pixels = [IO.File]::ReadAllBytes((Join-Path $Diag $Frame))
            if ($Pixels.Length -ne 640 * 480 * 2) {
                throw "Wrong Doom framebuffer size for run $Run"
            }
            # A mode set clears the framebuffer before the first demo frame.
            foreach ($Byte in $Pixels) {
                if ($Byte -ne 0) { $SawGraphics = $true; break }
            }
            if ($SawGraphics) {
                [IO.File]::WriteAllText((Join-Path $Diag "graphics-$Run.txt"), $Regs)
                Write-Host "Run ${Run}: protected mode, VGA 13h, nonblank frame"
            }
        }
        if ($Regs -match '\bpm=0 vm86=0\b.*\bvideomode=03\b') {
            $DosText = Read-DosScreen $Run $Regs
            if ($DosText.Contains("PICO286 DOOM RETURN $Run")) {
                if (!$SawGraphics) { throw "Run $Run returned without observed protected VGA mode" }
                [IO.File]::WriteAllText((Join-Path $Diag "text-$Run.txt"), $DosText)
                [IO.File]::WriteAllText((Join-Path $Diag "return-$Run.txt"), $Regs)
                $null = Invoke-Debug "screen dos-$Run.rgb565"
                Write-Host "Run ${Run}: DOS resumed in real mode, VGA 03h"
                return
            }
        }
        Start-Sleep -Milliseconds 500
    }
    throw "Run $Run did not return to text-mode DOS within $TimeoutPerRun seconds"
}

try {
    # Isolated working directory: do not overwrite any real config or attach
    # either original disk image to the emulator.
    [IO.File]::WriteAllText((Join-Path $Diag 'pico_286.conf'), @"
[cpu]
cpu_model=80386
cpu_mhz=50
[memory]
total_memory_kb=8192
[compatibility]
int2f_enabled=0
[bios]
bios=normal
[boot]
boot_mode=normal
boot_order=hdd0
[disk_images]
image_dir=.
[hard_drives]
hdd0=boot.hdd
hdd1=games.hdd
[debug]
diagnostics_dir=.
log_truncate_on_start=1
log_max_bytes=67108864
debug_control_enabled=1
debug_control_command_path=command.txt
debug_control_response_path=response.txt
debug_control_artifact_dir=.
"@)
    $Process = Start-Process -FilePath $Exe -WorkingDirectory $Diag -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $Diag 'stdout.log') `
        -RedirectStandardError (Join-Path $Diag 'stderr.log')
    Wait-DoomReturn 1
    # Send space to the DOS PAUSE; do not reset the emulator or restore VGA
    # registers from the host between launches.
    $null = Invoke-Debug 'key 0x39'
    Wait-DoomReturn 2
} finally {
    if ($Process -and !$Process.HasExited) {
        $null = $Process.CloseMainWindow()
        if (!$Process.WaitForExit(5000)) { Stop-Process -Id $Process.Id }
        if (!$Process.WaitForExit(5000)) { throw 'Emulator shutdown timed out' }
    }
}

$GameTics = @()
foreach ($Run in 1,2) {
    $Stdout = & wsl --exec mtype -i $BootDisk "::/DOOM$Run.OUT"
    if ($LASTEXITCODE -ne 0) { throw "Missing guest stdout for run $Run" }
    $Text = ($Stdout -join "`n") + "`n" + [IO.File]::ReadAllText((Join-Path $Diag "text-$Run.txt"))
    if ($Text -notmatch '(?i)timed\s+([1-9][0-9]*)\s+gametics\s+in\s+([1-9][0-9]*)\s+realtics') {
        throw "Missing timedemo completion result for run $Run"
    }
    $GameTics += [int]$Matches[1]
    Write-Host "Run ${Run}: $($Matches[0])"
}
if ($GameTics[0] -ne $GameTics[1]) { throw 'Demo game-tick counts differ' }

$Trace = [IO.File]::ReadAllText($Log)
if ($Trace -match 'pm-fallback') { throw 'Protected-mode VGA fallback used' }
if ([regex]::Matches($Trace, 'INT10 ROM entry ax=0013').Count -ne 2 -or
    [regex]::Matches($Trace, 'INT10 set mode source=real requested=0x03 base=0x03 clear=1 old=0x13\b').Count -ne 2) {
    throw 'Expected two real-mode BIOS 13h entries and two 13h-to-03h restores; use the debug build'
}
Write-Output 'PASS: DOS4GW completed demo3 twice and returned to text-mode DOS after each run.'
