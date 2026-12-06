param(
    [string]$Exe = (Join-Path $PSScriptRoot '..\build\pico_286_win.exe'),
    [ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Tag = 'cpu386-loops',
    [ValidateRange(0, 12)][int[]]$Phase = (0..12),
    [switch]$VerifyOracle
)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$Build = Join-Path $Root 'homebrew\pico_286\build'
$Nasm = Join-Path $Root 'tools\nasm-3.01-win64\nasm-3.01\nasm.exe'
$Source = Join-Path $PSScriptRoot 'cpu386_loops.asm'
$Scan = Join-Path $Root 'tools\scan-download.ps1'
$Smoke = Join-Path $PSScriptRoot 'smoke_windows_build.ps1'
$Completed = 0
foreach ($Index in $Phase) {
    # Separate phases bound log size; every phase needs its exact completion marker.
    $Number = '{0:D2}' -f $Index
    $Rom = Join-Path $Build "cpu386_loops_$Number.bin"
    & $Nasm -f bin "-DLOOPS_PHASE=$Index" $Source -o $Rom `
        -l (Join-Path $Build "cpu386_loops_$Number.lst")
    if ($LASTEXITCODE -ne 0) { throw "NASM failed for phase $Number" }
    if ((Get-Item -LiteralPath $Rom).Length -ne 65536) { throw 'Invalid ROM size' }
    & $Scan $Rom
    & $Smoke -Exe $Exe -Tag "$Tag-$Number" -Rom $Rom -Seconds 180 `
        -SuccessMessage "CPU386 LOOPS PASS phase=$Number cases=8192"
    $Completed++
}
if ($VerifyOracle) {
    # A wrong EIP and a wrong ECX must each fail at the intended first check.
    $Oracles = @(
        @{Name='ip'; Macro='LOOPS_BAD_ORACLE'; Check='00000002'; Got='00001040'; Want='00001041'},
        @{Name='count'; Macro='LOOPS_BAD_COUNT_ORACLE'; Check='00000004'; Got='0000FFFF'; Want='0000FFFE'}
    )
    foreach ($Oracle in $Oracles) {
        $Name = $Oracle.Name
        $BadRom = Join-Path $Build "cpu386_loops_bad_$Name.bin"
        & $Nasm -f bin -DLOOPS_PHASE=0 "-D$($Oracle.Macro)=1" $Source -o $BadRom
        if ($LASTEXITCODE -ne 0) { throw 'Negative-oracle assembly failed' }
        & $Scan $BadRom
        $Rejected = $false
        try {
            & $Smoke -Exe $Exe -Tag "$Tag-oracle-$Name" -Rom $BadRom -Seconds 20 `
                -SuccessMessage 'CPU386 LOOPS PASS phase=00 cases=8192'
        } catch {
            $Log = Join-Path $Root "patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\diagnostics\compiler-$Tag-oracle-$Name\pico_286.log"
            $Text = Get-Content -LiteralPath $Log -Raw
            $Expected = "CPU386 LOOPS FAIL phase=00 case=00000000 check=$($Oracle.Check) step=00000000 got=$($Oracle.Got) want=$($Oracle.Want)"
            $Rejected = $Text.Contains($Expected)
            if (!$Rejected) { throw }
        }
        if (!$Rejected) { throw "Wrong LOOP $Name oracle unexpectedly passed" }
        Write-Output "PASS negative oracle: deliberately wrong $Name was rejected."
    }
}
Write-Output "PASS LOOP/JCXZ phases=$Completed cases=$($Completed * 8192)"
