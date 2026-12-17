param([Parameter(Mandatory)][string]$Folder)
$ErrorActionPreference = 'Stop'
$frames = Import-Csv (Join-Path $Folder 'frames.csv')
$memory = Import-Csv (Join-Path $Folder 'memory.csv')
$peak = ($memory | ForEach-Object { [long]$_.private_bytes } | Measure-Object -Maximum).Maximum
$failed = $peak -ge 2000000000
$summary = foreach ($section in 'route1','route2','route3','roam') {
    $rows = @($frames | Where-Object section -eq $section)
    $duration = if ($section -eq 'roam') { 600 } else { 90 }
    if (!$rows.Count -or [double]$rows[-1].elapsed_ms -lt ($duration*1000-100)) {
        throw "Incomplete $section"
    }
    $sorted = @($rows | ForEach-Object { [double]$_.frame_ms } | Sort-Object)
    $p95 = $sorted[[Math]::Ceiling($sorted.Count*0.95)-1]
    $stalls = @($sorted | Where-Object { $_ -ge 100 }).Count
    if ($p95 -gt 35) { $failed = $true }
    if ($stalls) { Write-Warning "Review $section for repeatable 100 ms stalls in district.log" }
    [pscustomobject]@{
        Section = $section
        Frames = $rows.Count
        P95ms = $p95
        MaxMs = $sorted[-1]
        Stalls100ms = $stalls
    }
}
$summary | Export-Csv -NoTypeInformation (Join-Path $Folder 'summary.csv')
$summary | Format-Table
Write-Output "Peak sampled private bytes $peak"
if ($failed) { throw 'Frame time or memory target missed.' }
