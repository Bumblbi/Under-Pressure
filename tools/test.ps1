[CmdletBinding()]
param(
    [string]$Godot = "$PSScriptRoot\..\artifacts\godot\Godot_v4.7.2-stable_win64_console.exe",
    [switch]$Graphics
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..").Path
$engine = (Resolve-Path -LiteralPath $Godot).Path
$game = Join-Path $root 'game'
$logs = Join-Path $root 'artifacts\Hall12\logs'
New-Item -ItemType Directory -Force -Path $logs, "$root\artifacts\Hall12\play" | Out-Null

function Invoke-SpektrCheck([string]$Name,[string]$Pass,[string[]]$Flags,[switch]$Window) {
    $out = Join-Path $logs "$Name-out.log"
    $err = Join-Path $logs "$Name-err.log"
    $log = Join-Path $logs "$Name.log"
    $params = @('--audio-driver','Dummy','--log-file',$log)
    if ($Window) {
        $params += @('--max-fps','30','--resolution','1440x810','--quit-after','1050')
    } else {
        $params += @('--headless','--fixed-fps','60','--quit-after','61000')
    }
    $params += $Flags
    $cli = ($params | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $proc = Start-Process -FilePath $engine -ArgumentList $cli -WorkingDirectory $game -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err -Wait -PassThru
    $text = (Get-Content -Raw -Encoding utf8 -LiteralPath $log) + (Get-Content -Raw -Encoding utf8 -LiteralPath $err)
    if ($proc.ExitCode -ne 0 -or $text -match 'ERROR:|WARNING:|FAIL\b|SCRIPT ERROR' -or ($Pass -and $text -notmatch $Pass)) {
        Get-Content -Encoding utf8 -LiteralPath $log -Tail 10
        Get-Content -Encoding utf8 -LiteralPath $err -First 10
        throw "Failed $Name, see $logs"
    }
    Write-Output "PASS $Name"
}

Invoke-SpektrCheck import 'Godot Engine' @('--import')
$checks = [ordered]@{
    room = 'RESOURCES sections=9'
    batch = 'BATCH PASS'
    chemistry = 'ECONOMY PASS'
    account = 'SAVE PASS'
    fx = 'FX PASS'
    cargo = 'CARGO PASS'
    cart = 'CART PASS'
    raw = 'RAW PASS'
    line = 'LINE PASS'
    machine = 'MACHINE PASS'
    art = 'ART PASS'
    wing = 'WINGS checks=\d+ failed=0'
    upper = 'UPPER checks=\d+ failed=0'
    walk = 'WALK checks=\d+ failed=0'
    rails = 'RAILS checks=\d+ failed=0'
    trial = 'INPUT TRIAL PASS'
    route = 'WALKTHROUGH PASS'
    spills = 'SPILLS PASS'
    dial = 'CAPTURE PASS'
}
foreach ($name in $checks.Keys) {
    Invoke-SpektrCheck $name $checks[$name] @('--script',"../tests/$($name)_test.gd")
}
Invoke-SpektrCheck full 'CONTRACT PASS 3' @('--script','../tests/contract_route.gd','--','--full')
Invoke-SpektrCheck recover 'RECOVERY PASS' @('--script','../tests/contract_route.gd','--','--recover')
if ($Graphics) {
    Invoke-SpektrCheck gamecheck 'INPUT PASS' @('--script','../tests/gamecheck.gd') -Window
    Invoke-SpektrCheck proof 'PROOF PASS' @('--script','../tests/proof.gd') -Window
}
