param([Parameter(Mandatory)][string]$Folder)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Folder).Path
$driver = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\tests\DistrictRun.gd')).Path
$log = Join-Path $root ("playtest-" + [guid]::NewGuid().ToString('N') + '.log')
$previous = $env:NAIROBI_PREVIEW
Push-Location -LiteralPath (Join-Path $root 'Fresh Portable')
try {
    $env:NAIROBI_PREVIEW = $root
    $binary = (Resolve-Path -LiteralPath 'runtime\Godot.exe').Path
    if ((Get-AuthenticodeSignature $binary).Status -ne 'Valid') { throw 'Invalid portable engine signature' }
    $arguments = '--headless --main-pack NairobiUnderground.pck --fixed-fps 60 --log-file "{0}" --script "{1}" --quit-after 12000 -- --playtest' -f $log,$driver
    $game = Start-Process -FilePath $binary -WorkingDirectory $PWD.Path -WindowStyle Hidden -ArgumentList $arguments -PassThru
    if (!$game.WaitForExit(60000)) {
        $game.Kill()
        throw 'Portable game test timed out'
    }
    if ($game.ExitCode -ne 0 -or !(Test-Path -LiteralPath $log) -or
        !(Select-String -LiteralPath $log -Pattern '^WINDOWS_PLAYTEST_OK$' -Quiet) -or
        (Select-String -LiteralPath $log -Pattern '^(SCRIPT ERROR:|ERROR: (?!Failed to read the root certificate store\.$))' -Quiet)) {
        throw "Inspect $log"
    }
    Get-Content -LiteralPath $log
} finally {
    $env:NAIROBI_PREVIEW = $previous
    Pop-Location
}
