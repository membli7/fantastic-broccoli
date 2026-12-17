$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$folder = Join-Path $PSScriptRoot ('build\district-' + (Get-Date -Format yyyyMMdd-HHmmss))
[void][IO.Directory]::CreateDirectory($folder)
$env:NAIROBI_PREVIEW = $folder
$pack = Join-Path $folder 'district.pck'
$log = Join-Path $folder 'district.log'
$engine = Join-Path $PSScriptRoot '.tools\Godot_v4.8-stable_win64.exe'
$driver = Join-Path $PSScriptRoot 'tests\DistrictRun.gd'
$power = Get-CimInstance Win32_Battery
Write-Output "Battery status $($power.BatteryStatus) $folder"
if ($power.BatteryStatus -eq 1) { throw 'Plug in the laptop for this benchmark.' }
& .\.tools\Godot_v4.8-stable_win64_console.exe --headless --log-file (Join-Path $folder 'pack.log') --export-pack 'Windows Desktop' $pack | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
$arguments = '--main-pack "{0}" --log-file "{1}" --script "{2}" --resolution 1280x720 --quit-after 36000' -f $pack,$log,$driver
$game = Start-Process -FilePath $engine -ArgumentList $arguments -PassThru -WorkingDirectory $folder -WindowStyle Hidden
$timer = [Diagnostics.Stopwatch]::StartNew()
$peak = 0
$memory = [IO.StreamWriter]::new((Join-Path $folder 'memory.csv'))
try {
    $memory.WriteLine('elapsed_ms,private_bytes')
    while (!$game.WaitForExit(500)) {
        $game.Refresh()
        $bytes = $game.PrivateMemorySize64
        $peak = [Math]::Max([long]$peak,[long]$bytes)
        $memory.WriteLine("$($timer.ElapsedMilliseconds),$bytes")
        $memory.Flush()
        if ($timer.Elapsed.TotalMinutes -gt 20) { $game.Kill()
            throw 'Benchmark timed out' }
    }
} finally { $memory.Dispose() }
Write-Output "Peak sampled private bytes $peak"
Get-Content -LiteralPath $log -Tail 12
if ($game.ExitCode -ne 0 -or !(Select-String -LiteralPath $log -Pattern '^DISTRICT_RUN_OK' -Quiet) -or (Select-String -LiteralPath $log -Pattern '^(SCRIPT ERROR|ERROR):' -Quiet)) {
    throw "Inspect $log"
}
& (Join-Path $PSScriptRoot 'DistrictReport.ps1') -Folder $folder
