$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$engine = '.\.tools\Godot_v4.8-stable_win64_console.exe'
$desktop = '.\.tools\Godot_v4.8-stable_win64.exe'
if ((Get-AuthenticodeSignature $desktop).Status -ne 'Valid') { throw 'Godot desktop signature invalid' }
$folder = Join-Path $PSScriptRoot ('build\release-' + (Get-Date -Format yyyyMMdd-HHmmss))
$portable = Join-Path $folder 'Portable'
$standalone = Join-Path $folder 'Standalone'
[void][IO.Directory]::CreateDirectory((Join-Path $portable 'runtime'))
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
Invoke-ReleaseStep standalone @('--export-release','Windows Desktop',(Join-Path $standalone 'NairobiUnderground.exe'))
Invoke-ReleaseStep portable @('--export-pack','Windows Desktop',(Join-Path $portable 'NairobiUnderground.pck'))
Copy-Item -LiteralPath $desktop -Destination (Join-Path $portable 'runtime\Godot.exe')
Copy-Item -LiteralPath 'release\Play.cmd' -Destination $portable
Add-Type -AssemblyName System.IO.Compression.FileSystem
foreach ($dir in $portable,$standalone) {
    Copy-Item -LiteralPath $notices,'release\PLAY.txt','release\KNOWN-ISSUES.txt' -Destination $dir
    Copy-Item -LiteralPath 'assets\CREDITS.md' -Destination (Join-Path $dir 'CREDITS.txt')
    $edition = Split-Path $dir -Leaf
    $archive = Join-Path $folder "NairobiUnderground-Windows-x64-$edition.zip"
    [IO.Compression.ZipFile]::CreateFromDirectory($dir,$archive)
    $clean = Join-Path $folder "Fresh $edition"
    [IO.Compression.ZipFile]::ExtractToDirectory($archive,$clean)
    foreach ($file in Get-ChildItem -LiteralPath $dir -Recurse -File) {
        $copy = Join-Path $clean $file.FullName.Substring($dir.Length+1)
        if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath $copy).Hash) { throw "Mismatch in $copy" }
    }
    "$( (Get-FileHash -LiteralPath $archive).Hash )  $(Split-Path $archive -Leaf)" | Add-Content -Encoding ASCII -LiteralPath (Join-Path $folder 'SHA256SUMS.txt')
}
Get-Content -LiteralPath (Join-Path $folder 'SHA256SUMS.txt')
& (Join-Path $PSScriptRoot 'release\VerifyPortable.ps1') -Folder $folder
