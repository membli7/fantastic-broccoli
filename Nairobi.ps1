param([ValidateSet('Setup','Run','Editor','Export','Test','Check','Pack','Verify','Standalone')][string]$Action='Setup')
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$tools = Join-Path $PSScriptRoot '.tools'
$build = Join-Path $PSScriptRoot 'build'
$engine = Join-Path $tools 'Godot_v4.8-stable_win64_console.exe'
$gui = Join-Path $tools 'Godot_v4.8-stable_win64.exe'
$exe = Join-Path $build 'NairobiUnderground.exe'
$templates = Join-Path $tools 'editor_data/export_templates/4.8.stable'
foreach ($dir in @($tools,$build,$templates)) {
    [void][IO.Directory]::CreateDirectory($dir)
    [IO.File]::WriteAllText((Join-Path $dir '.gdignore'),'')
}
[IO.File]::WriteAllText((Join-Path $tools '_sc_'),'')
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Install-ArchiveMembers($suffix,$digest,$members,$destination) {
    $name = "Godot_v4.8-stable_$suffix"
    $file = Join-Path $tools $name
    $local = Join-Path $env:USERPROFILE "Downloads/$name"
    if (Test-Path -LiteralPath $local) { $file = $local }
    if (!(Test-Path -LiteralPath $file) -or (Get-FileHash -LiteralPath $file).Hash -ne $digest) {
        $file = Join-Path $tools $name
        $url = "https://github.com/godotengine/godot-builds/releases/download/4.8-stable/$name"
        Write-Host "Fetching $name from the official Godot release"
        $platform = if ($suffix -eq 'win64.exe.zip') { 'windows.64' } else { 'templates' }
        $mirror = "https://downloads.godotengine.org/?version=4.8&flavor=stable&slug=$suffix&platform=$platform"
        foreach ($source in @($mirror, $url)) {
            curl.exe --fail --location --retry 2 --connect-timeout 25 --progress-bar --continue-at - --output "$file.part" $source
            if ($LASTEXITCODE -eq 0) { break }
        }
        if ($LASTEXITCODE -ne 0) { throw "Download failed. Run Setup again to resume $name." }
        if ((Get-FileHash -LiteralPath "$file.part").Hash -ne $digest) { throw "Checksum mismatch. Discard $file.part and retry." }
        Move-Item -LiteralPath "$file.part" -Destination $file -Force
    }
    Write-Host "SHA-256 verified for $name"
    $zip = [IO.Compression.ZipFile]::OpenRead($file)
    try {
        foreach ($entryName in $members) {
            $entry = $zip.GetEntry($entryName)
            if (!$entry) { throw "Missing archive entry $entryName" }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,(Join-Path $destination $entry.Name),$true)
        }
    } finally { $zip.Dispose() }
}
function Assert-EngineLog($log) {
    if (Select-String -LiteralPath $log -Pattern '^(SCRIPT ERROR:|ERROR: (?!Failed to read the root certificate store\.$))' -Quiet) {
        throw "Unexpected engine errors. Inspect $log"
    }
}
function Invoke-Engine {
    & $engine @args
    if ($LASTEXITCODE -ne 0) { throw "Godot exited with $LASTEXITCODE" }
}
if ($Action -eq 'Setup') {
    Install-ArchiveMembers 'win64.exe.zip' 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001' @('Godot_v4.8-stable_win64.exe','Godot_v4.8-stable_win64_console.exe') $tools
    Invoke-Engine --version
    Invoke-Engine --headless --import
    Invoke-Engine --headless --quit-after 3
    Install-ArchiveMembers 'export_templates.tpz' 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78' @('templates/windows_release_x86_64.exe','templates/windows_debug_x86_64.exe','templates/version.txt') $templates
}
if ($Action -eq 'Editor') { Start-Process -FilePath $gui -ArgumentList '--editor' -WorkingDirectory $PSScriptRoot }
if ($Action -eq 'Run') { Start-Process -FilePath $gui -WorkingDirectory $PSScriptRoot }
if ($Action -in 'Setup','Check','Pack','Export','Test','Verify') {
    $log = Join-Path $build 'check.log'
    $timer = [Diagnostics.Stopwatch]::StartNew()
    Invoke-Engine --headless --log-file $log --script res://tests/Framework.gd --fixed-fps 60 --quit-after 40000
    Write-Host "Headless suite time including startup: $($timer.ElapsedMilliseconds) ms"
    if (!(Select-String -LiteralPath $log -Pattern '^FRAMEWORK_CHECK_OK$' -Quiet)) {
        throw 'Framework checks did not finish.'
    }
    Assert-EngineLog $log
}
if ($Action -eq 'Standalone') {
    # Release templates may ignore external --script. Embed the suite only in a
    # dedicated test export so the normal game never ships a test entry point.
    $stage = Join-Path $build 'verification'
    [void][IO.Directory]::CreateDirectory($stage)
    foreach ($name in @('actors','activities','core','ui','vehicles','tests','world','Main.tscn')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $stage -Recurse -Force
    }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $cfg = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'project.godot'))
    [IO.File]::WriteAllText((Join-Path $stage 'project.godot'),$cfg.Replace('[application]',"[application]`nrun/main_loop_type=`"YardStress`""),$utf8)
    $preset = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'export_presets.cfg'))
    [IO.File]::WriteAllText((Join-Path $stage 'export_presets.cfg'),$preset.Replace(',tests/Framework.gd',''),$utf8)
    $script = Join-Path $stage 'tests/Framework.gd'
    [IO.File]::WriteAllText($script,"class_name YardStress`n"+[IO.File]::ReadAllText($script),$utf8)
    $candidate = Join-Path $stage 'YardStress.exe'
    Invoke-Engine --headless --path $stage --import
    Invoke-Engine --headless --path $stage --export-release 'Windows Desktop' $candidate
    $report = Join-Path $stage 'standalone-check.log'
    $receipt = Join-Path $stage 'standalone-result.txt'
    [IO.File]::WriteAllText($receipt,'')
    $arguments = '--headless --fixed-fps 60 --quit-after 40000 --log-file "{0}" -- --standalone-check' -f $report
    $test = Start-Process -FilePath $candidate -WorkingDirectory $stage -ArgumentList $arguments -PassThru
    try {
        if (!$test.WaitForExit(45000)) {
            $test.Kill()
            throw 'Standalone checks timed out.'
        }
        Get-Content -LiteralPath $report -Tail 12
        Assert-EngineLog $report
        Write-Host "Standalone exit code: $($test.ExitCode)"
        if ($test.ExitCode -ne 0 -or !(Select-String -LiteralPath $receipt -Pattern '^FRAMEWORK_CHECK_OK$' -Quiet)) {
            throw 'Standalone gameplay suite did not pass.'
        }
        Write-Host 'Standalone gameplay suite passed.'
    } finally { $test.Dispose() }
}
if ($Action -eq 'Verify') {
    $pack = Join-Path $build "yard-$([guid]::NewGuid().ToString('N')).pck"
    try {
        Invoke-Engine --headless --log-file (Join-Path $build 'pack-check.log') --export-pack 'Windows Desktop' $pack
        Assert-EngineLog (Join-Path $build 'pack-check.log')
        $report = Join-Path $build 'exported-check.log'
        Invoke-Engine --headless --main-pack $pack --log-file $report --script (Join-Path $PSScriptRoot 'tests/Framework.gd') --fixed-fps 60 --quit-after 40000
        Assert-EngineLog $report
        if (!(Select-String -LiteralPath $report -Pattern '^FRAMEWORK_CHECK_OK$' -Quiet)) { throw 'Incomplete exported suite' }
        Write-Host 'Exported PCK suite passed. Starting rendered benchmark.'
        $report = Join-Path $build 'yard-timing.log'
        $env:NAIROBI_PREVIEW = $build
        Invoke-Engine --main-pack $pack --log-file $report --script (Join-Path $PSScriptRoot 'tests/YardBenchmark.gd') --quit-after 720
        foreach ($view in 'estate','bridge','market','garage','grid','blackout','garage_menu','body','apartments','matatu') {
            if (!(Test-Path -LiteralPath (Join-Path $build "$view.png"))) { throw "Missing $view preview" }
        }
        Assert-EngineLog $report
        if (!(Select-String -LiteralPath $report -Pattern '^DISTRICT_PREVIEW_OK' -Quiet)) { throw 'District preview failed' }
        if (!(Select-String -LiteralPath $report -Pattern '^YARD_TIMING_OK' -Quiet)) { throw 'Incomplete yard benchmark' }
    } finally {
        if (Test-Path -LiteralPath $pack) { Remove-Item -LiteralPath $pack }
    }
}
if ($Action -in 'Setup','Export','Test','Pack') {
    $stage = Join-Path $build ([guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($stage)
    $candidate = Join-Path $stage 'NairobiUnderground.exe'
    try {
        Invoke-Engine --headless --log-file (Join-Path $build 'export.log') --export-release 'Windows Desktop' $candidate
        Assert-EngineLog (Join-Path $build 'export.log')
        if (!(Test-Path -LiteralPath $candidate -PathType Leaf) -or (Get-Item -LiteralPath $candidate).Length -eq 0) {
            throw 'No fresh Windows executable was produced.'
        }
        if ($Action -ne 'Pack') {
            $test = Start-Process -FilePath $candidate -WorkingDirectory $stage -ArgumentList '--quit-after 90' -PassThru
            try {
                if (!$test.WaitForExit(30000)) {
                    if (!$test.HasExited) { $test.Kill(); [void]$test.WaitForExit(5000) }
                    throw 'Launch test timed out'
                }
                if ($test.ExitCode -ne 0) { throw "Windows launch failed with $($test.ExitCode)" }
                Write-Host 'Windows launch test passed.'
            } finally { $test.Dispose() }
        } else {
            Write-Warning 'Pack only. Standalone launch remains unverified.'
        }
        Move-Item -LiteralPath $candidate -Destination $exe -Force
        Write-Host "Built $exe"
    } finally {
        if (Test-Path -LiteralPath $candidate) { Remove-Item -LiteralPath $candidate }
        if (!(Get-ChildItem -LiteralPath $stage -Force)) { [IO.Directory]::Delete($stage) }
    }
}
