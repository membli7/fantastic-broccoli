$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$engine = '.\.tools\Godot_v4.8-stable_win64_console.exe'
$desktop = '.\.tools\Godot_v4.8-stable_win64.exe'
if ((Get-AuthenticodeSignature $desktop).Status -ne 'Valid') { throw 'Godot desktop signature invalid' }
$folder = Join-Path $PSScriptRoot ('build\release-' + (Get-Date -Format yyyyMMdd-HHmmss))
$standalone = Join-Path $folder 'Standalone'
[void][IO.Directory]::CreateDirectory($standalone)
Write-Output $folder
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
Invoke-ReleaseStep standalone @('--export-pack','Windows Desktop',(Join-Path $standalone 'NairobiUnderground.pck'))
Copy-Item -LiteralPath $desktop -Destination (Join-Path $standalone 'NairobiUnderground.exe')
Add-Type -AssemblyName System.IO.Compression.FileSystem
Copy-Item -LiteralPath $notices,'release\PLAY.txt','release\KNOWN-ISSUES.txt' -Destination $standalone
Copy-Item -LiteralPath 'assets\CREDITS.md' -Destination (Join-Path $standalone 'CREDITS.txt')
$archive = Join-Path $folder 'NairobiUnderground-Windows-x64-Standalone.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($standalone,$archive)
$clean = Join-Path $folder 'Fresh Standalone'
[IO.Compression.ZipFile]::ExtractToDirectory($archive,$clean)
foreach ($file in Get-ChildItem -LiteralPath $standalone -File) {
    $copy = Join-Path $clean $file.Name
    if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath $copy).Hash) { throw "Mismatch in $copy" }
}
"$((Get-FileHash -LiteralPath $archive).Hash)  $(Split-Path $archive -Leaf)" | Set-Content -Encoding ASCII -LiteralPath (Join-Path $folder 'SHA256SUMS.txt')
Get-Content -LiteralPath (Join-Path $folder 'SHA256SUMS.txt')
& (Join-Path $PSScriptRoot 'release\VerifyPortable.ps1') -Folder $folder -Standalone
