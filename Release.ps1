$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$engine = '.\.tools\Godot_v4.8-stable_win64_console.exe'
$desktop = '.\.tools\Godot_v4.8-stable_win64.exe'
if ((Get-AuthenticodeSignature $desktop).Status -ne 'Valid') { throw 'Godot desktop signature invalid' }
# Keep the existing play folder so shortcuts continue to work.
$folder = Join-Path $PSScriptRoot 'build\release-20261217-164535'
$standalone = Join-Path $folder 'Fresh Standalone'
$exe = Join-Path $standalone 'NairobiUnderground.exe'
if (Get-Process -Name NairobiUnderground -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }) {
    throw 'Close Nairobi Underground before updating its files.'
}
[void][IO.Directory]::CreateDirectory($standalone)
Write-Output $standalone
function Invoke-ReleaseStep($name, $options) {
    $log = Join-Path $folder "$name.log"
    & $engine --headless --log-file $log @options | Out-Null
    if ($LASTEXITCODE -ne 0 -or !(Test-Path $log) -or (Select-String -LiteralPath $log -Pattern '^(SCRIPT ERROR:|ERROR: (?!Failed to read the root certificate store\.$))|Storing File: res://(release/|tests/(Framework|YardBenchmark|DistrictRun))' -Quiet)) {
        throw "Inspect $log"
    }
}
$notices = Join-Path $folder 'GODOT-LICENSES.txt'
Invoke-ReleaseStep notices @('--script','res://release/Notices.gd','--',$notices)
if (!(Select-String -LiteralPath $notices -Pattern 'Permission is hereby granted' -Quiet)) { throw 'Missing engine notices' }
# Godot discovers a sibling pack by basename. Keep the signed binary byte-identical.
$pack = Join-Path $folder 'next.pck'
Invoke-ReleaseStep standalone @('--export-pack','Windows Desktop',$pack)
if (!(Test-Path -LiteralPath $exe) -or (Get-FileHash $exe).Hash -ne (Get-FileHash $desktop).Hash) {
    Copy-Item -LiteralPath $desktop -Destination $exe
}
Move-Item -LiteralPath $pack -Destination (Join-Path $standalone 'NairobiUnderground.pck') -Force
Copy-Item -LiteralPath $notices,'release\PLAY.txt','release\KNOWN-ISSUES.txt' -Destination $standalone
Copy-Item -LiteralPath 'assets\CREDITS.md' -Destination (Join-Path $standalone 'CREDITS.txt')
& (Join-Path $PSScriptRoot 'release\VerifyPortable.ps1') -Folder $folder -Standalone
