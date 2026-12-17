param([Parameter(Mandatory)][string]$Folder, [switch]$Standalone)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Folder).Path
$driver = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\tests\DistrictRun.gd')).Path

$previous = $env:NAIROBI_PREVIEW
$edition = if ($Standalone) { 'Fresh Standalone' } else { 'Fresh Portable' }
Push-Location -LiteralPath (Join-Path $root $edition)
try {
    $env:NAIROBI_PREVIEW = $root
    $name = if ($Standalone) { 'NairobiUnderground.exe' } else { 'runtime\Godot.exe' }
    $binary = (Resolve-Path -LiteralPath $name).Path
    if ((Get-AuthenticodeSignature $binary).Status -ne 'Valid') { throw 'Invalid portable engine signature' }

    if ($Standalone) {
        if ((Get-FileHash $binary).Hash -ne (Get-FileHash (Join-Path $PSScriptRoot '..\.tools\Godot_v4.8-stable_win64.exe')).Hash) { throw 'Engine hash mismatch' }
        if (!(Test-Path -LiteralPath 'NairobiUnderground.pck')) { throw 'Missing game pack' }
    }
    $checks = [ordered]@{playtest='WINDOWS_PLAYTEST_OK'}
    if ($Standalone) { $checks['night'] = 'LAST_LIGHT_OK' }
    foreach ($check in $checks.Keys) {
        $log = Join-Path $root ($check + '-' + [guid]::NewGuid().ToString('N') + '.log')
        $arguments = '--headless --fixed-fps 60 --log-file "{0}" --script "{1}" --quit-after 22000 -- --{2}' -f $log,$driver,$check
        if (!$Standalone) { $arguments = '--main-pack NairobiUnderground.pck ' + $arguments }
        $game = Start-Process -FilePath $binary -WorkingDirectory $PWD.Path -WindowStyle Hidden -ArgumentList $arguments -PassThru
        if (!$game.WaitForExit(120000)) {
            $game.Kill()
            throw 'Portable game test timed out'
        }
        if ($game.ExitCode -ne 0 -or !(Test-Path -LiteralPath $log) -or
            !(Select-String -LiteralPath $log -Pattern ('^' + $checks[$check] + '$') -Quiet) -or
            (Select-String -LiteralPath $log -Pattern '^(SCRIPT ERROR:|ERROR: (?!Failed to read the root certificate store\.$))' -Quiet)) {
            throw "Inspect $log"
        }
        Get-Content -LiteralPath $log
    }
} finally {
    $env:NAIROBI_PREVIEW = $previous
    Pop-Location
}
