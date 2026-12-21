# PowerShell 7. Run from a checkout with the Godot editor on PATH, or supply -Godot.
param([string]$Godot = "godot", [int]$Port = 32707)

$ErrorActionPreference = 'Stop'
$Godot = (Get-Command $Godot -CommandType Application).Source

function Assert-Log([string]$Name, [string]$Marker) {
    $log = Get-Content -Raw -LiteralPath "$run/$Name.log"
    if (!$log -or $log -match 'ERROR:|FAIL |WARNING:' -or $log -notmatch $Marker) {
        throw "$Name failed. See $run/$Name.log`n$log"
    }
    Write-Output "PASS $Name"
}

function Start-Peer([string]$Name, [string[]]$Params, [string]$Script = 'lan') {
    $arguments = @('--headless', '--path', '.', '--log-file', "$run/$Name.log",
        '--script', "res://tests/$Script.gd", '--', '--loopback', '--port', "$Port") + $Params
    $process = Start-Process -FilePath $Godot -ArgumentList $arguments -WindowStyle Hidden -PassThru
    return $process
}

function Invoke-ShiftTest {
    $hostPeer = Start-Peer 'shift-host' @('--host','--shift','0') 'shift_net'
    $deadline = (Get-Date).AddSeconds(15)
    while (!(Test-Path "$run/shift-host.log") -or !(Select-String -Quiet -SimpleMatch -Path "$run/shift-host.log" -Pattern 'SHIFT READY')) {
        if ($hostPeer.HasExited -or (Get-Date) -gt $deadline) { throw 'Shift host failed' }
        Start-Sleep -Milliseconds 100
    }
    $client = Start-Peer 'shift-client' @('--join','127.0.0.1') 'shift_net'
    foreach ($peer in @($hostPeer,$client)) {
        if (!$peer.WaitForExit(65000) -or $peer.ExitCode -ne 0) { throw "Shift peer failed. See $run" }
    }
    $results = foreach ($name in 'shift-host','shift-client') {
        (Select-String -Path "$run/$name.log" -Pattern '^RESULT ').Line
    }
    Assert-Log 'shift-host' 'SHIFT NET PASS host'
    Assert-Log 'shift-client' 'SHIFT NET PASS join'
    if ($results.Count -ne 2 -or $results[0] -ne $results[1]) { throw 'Shift results differ' }
}

function Invoke-LanTest([int]$Count, [switch]$Incident, [switch]$Crew, [switch]$Portable) {
    $peers = [ordered]@{}
    $extra = @()
    $marker = 'PLAYING host'
    if ($Count -eq 2 -and $Incident) {
        $extra = @('--incident')
        $marker = 'READY FLOODED'
    }
    if ($Crew) {
        $extra = @('--crew')
        $marker = 'CREW READY'
    }
    if ($Portable) {
        $extra = @('--portable')
        $marker = 'PORTABLE READY'
    }
    if ($Count -eq 4) {
        $extra = @('--crowd')
        $marker = 'READY FOR LATE JOIN'
    }
    $tag = if ($Incident) { 'incident' } elseif ($Crew) { 'crew' } elseif ($Portable) { 'portable' } else { "$Count" }
    $peers["host-$tag"] = Start-Peer "host-$tag" (@('--host') + $extra)
    $log = "$run/host-$tag.log"
    $deadline = (Get-Date).AddSeconds(12)
    while (!(Test-Path -LiteralPath $log) -or !(Select-String -Quiet -SimpleMatch -Path $log -Pattern $marker)) {
        if ((Get-Date) -gt $deadline) { throw "Host did not start. See $log" }
        Start-Sleep -Milliseconds 100
    }
    for ($i = 1; $i -lt $Count; $i++) {
        $name = "client-$tag-$i"
        $peers[$name] = Start-Peer $name (@('--join', '127.0.0.1') + $extra)
    }
    foreach ($entry in $peers.GetEnumerator()) {
        if (!$entry.Value.WaitForExit(24000)) { throw "Timeout $($entry.Key)" }
        Assert-Log $entry.Key 'LAN PASS'
        if ($entry.Value.ExitCode -ne 0) { throw "Exit $($entry.Value.ExitCode) from $($entry.Key)" }
    }
}

Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    $run = "artifacts/check-" + (Get-Date -Format "yyyyMMdd-HHmmss-fff")
    New-Item -ItemType Directory -Force $run | Out-Null
    New-Item -ItemType File -Force 'artifacts/.gdignore' | Out-Null
    & $Godot --headless --path . --log-file "$run/import.log" --import | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Import failed' }
    Assert-Log 'import' 'Godot Engine'
    & $Godot --headless --path . --log-file "$run/water.log" --quit-after 600 --script res://tests/water.gd
    Assert-Log 'water' 'WATER checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Water simulation test failed' }
    & $Godot --headless --path . --log-file "$run/systems.log" --quit-after 600 --script res://tests/systems.gd
    Assert-Log 'systems' 'SYSTEMS checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Systems test failed' }
    & $Godot --headless --path . --log-file "$run/solo.log" --fixed-fps 60 --quit-after 5000 --script res://tests/solo.gd
    Assert-Log 'solo' 'SOLO checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Solo test failed' }
    & $Godot --headless --path . --log-file "$run/flood.log" --fixed-fps 60 --quit-after 6000 --script res://tests/flood.gd
    Assert-Log 'flood' 'FLOOD checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Flood scene test failed' }
    & $Godot --headless --path . --log-file "$run/workshop.log" --fixed-fps 60 --quit-after 9000 --script res://tests/workshop.gd
    Assert-Log 'workshop' 'WORKSHOP checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Workshop failed' }
    & $Godot --headless --path . --log-file "$run/portable.log" --fixed-fps 60 --quit-after 6000 --script res://tests/portable.gd
    Assert-Log 'portable' 'PORTABLE checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Portable drain test failed' }
    & $Godot --headless --path . --log-file "$run/works.log" --fixed-fps 60 --quit-after 6000 --script res://tests/works.gd
    Assert-Log 'works' 'WORKS failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Station layout failed' }
    & $Godot --headless --path . --log-file "$run/collisions.log" --fixed-fps 60 --quit-after 6000 --script res://tests/collisions.gd
    Assert-Log 'collisions' 'COLLISION checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Collision test failed' }
    & $Godot --headless --path . --log-file "$run/shift-scene.log" --fixed-fps 60 --quit-after 15000 --script res://tests/shift_scene.gd
    Assert-Log 'shift-scene' 'SHIFT SCENE checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Shift scene failed' }
    & $Godot --headless --path . --log-file "$run/balance.log" --script res://tests/shift_balance.gd
    Assert-Log 'balance' 'BALANCE failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Balance failed' }
    & $Godot --headless --path . --log-file "$run/grades.log" --fixed-fps 60 --quit-after 20000 --script res://tests/grades.gd
    Assert-Log 'grades' 'GRADES checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'grades failed' }
    & $Godot --headless --path . --log-file "$run/spares.log" --fixed-fps 60 --quit-after 20000 --script res://tests/spares.gd
    Assert-Log 'spares' 'SPARES checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'spares failed' }
    & $Godot --headless --path . --log-file "$run/recovery.log" --fixed-fps 60 --quit-after 20000 --script res://tests/spares.gd -- --recover
    Assert-Log 'recovery' 'SPARES checks=\d+ failed=0'
    if ($LASTEXITCODE -ne 0) { throw 'Recovery failed' }
    Invoke-ShiftTest
    Invoke-LanTest 2
    Invoke-LanTest 4
    Invoke-LanTest 2 -Incident
    Invoke-LanTest 2 -Crew
    Invoke-LanTest 2 -Portable
    Write-Output "Logs in $run"
}
finally {
    Pop-Location
}
