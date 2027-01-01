[CmdletBinding()]
param(
    [string]$Godot = "$PSScriptRoot\..\artifacts\godot\Godot_v4.7.2-stable_win64_console.exe"
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..").Path
$engine = (Resolve-Path -LiteralPath $Godot).Path
$out = Join-Path $root 'build\Spektr12-Godot12\Windows'
$logs = Join-Path $root 'artifacts\Hall12\logs'
New-Item -ItemType Directory -Force -Path $out,$logs | Out-Null
$exe = Join-Path $out 'Spektr12.exe'
& $engine --headless --audio-driver Dummy --path "$root\game" --log-file "$logs\export.log" --export-release 'Windows Desktop' $exe *> "$logs\export-out.log"
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $exe)) { throw "Export failed. See $logs\export-out.log" }
$log = Get-Content -Raw -Encoding utf8 -LiteralPath "$logs\export-out.log"
if ($log -match 'ERROR:|WARNING:|res://[^\r\n]*(/tests/|_test\.|\.pem|\.key|\.pfx|\.keystore|export_credentials)') {throw "Review $logs\export-out.log"}
foreach ($name in (Get-ChildItem -LiteralPath "$root\game" -File -Filter '*.gd')) {
    if (!$log.Contains("res://$($name.BaseName).gdc")) {throw "Missing $name in export"}
}
Copy-Item -LiteralPath "$root\docs\Godot-Licenses.txt" -Destination $out
& python "$PSScriptRoot\audit_export.py" $exe
if ($LASTEXITCODE -ne 0) {throw 'Failed PE/PCK check'}
Get-FileHash -LiteralPath $exe
