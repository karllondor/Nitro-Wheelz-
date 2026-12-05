# Isolated release A/B, using llvmpipe on the hosted Windows runner.
$ErrorActionPreference = 'Stop'
$work = Join-Path $env:RUNNER_TEMP 'tatra-windows'
$env:TATRA_EVIDENCE = Join-Path $env:RUNNER_TEMP 'tatra-evidence'
New-Item -ItemType Directory $work,$env:TATRA_EVIDENCE | Out-Null
function Download($url, $name, $sha) {
    $file = Join-Path $work $name
    curl.exe -fsSL --retry 3 $url -o $file
    if ($LASTEXITCODE -ne 0 -or (Get-FileHash $file).Hash -ne $sha) { throw "Download failed: $name" }
    return $file
}
$url = 'https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable'
$editor = Download "${url}_win64.exe.zip" 'editor.zip' '731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953'
Expand-Archive $editor "$work/engine"
$godot = (Get-ChildItem "$work/engine/*console.exe").FullName
$tpz = Download "${url}_export_templates.tpz" 'templates.tpz' 'f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011'
$templates = "$env:APPDATA/Godot/export_templates/4.7.2.stable"
7z e $tpz 'templates/windows_*x86_64*.exe' "-o$templates" -y | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Template extraction failed' }
$mesa = Download 'https://github.com/pal1000/mesa-dist-win/releases/download/26.3.1/mesa3d-26.3.1-release-msvc.7z' 'mesa.7z' '64e84cf13d67dd354640bf443ed0445e6a83afd06a5729f0750b3744d633b3f1'
7z x $mesa "-o$work/mesa" -y | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Mesa extraction failed' }
$dll = Get-ChildItem "$work/mesa" -Recurse -Filter opengl32.dll | Where-Object { $_.FullName -match '[\\/]x64[\\/]' } | Select-Object -First 1
if (!$dll) { throw 'Mesa x64 driver missing' }
$env:GALLIUM_DRIVER = 'llvmpipe'
$env:LIBGL_ALWAYS_SOFTWARE = '1'
$failures = @()
foreach ($lane in 'original', 'native') {
    $project = "$work/$lane"
    $bin = "$work/bin-$lane"
    New-Item -ItemType Directory $bin | Out-Null
    $stage = if ($lane -eq 'original') { '--original-only' } else { '--qualify' }
    python labs/tatra_terrain3d/stage.py $project $stage
    if ($LASTEXITCODE -ne 0) { throw 'Staging failed' }
    & $godot --headless --path $project --editor --import | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Import failed' }
    & $godot --headless --path $project --export-release 'Windows x86_64' "$bin/tatra.exe" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
    # Supply user-space GL only beside the temporary test executable.
    foreach ($library in 'opengl32.dll','libgallium_wgl.dll','libglapi.dll','dxil.dll') {
        $src = Join-Path $dll.DirectoryName $library
        if (Test-Path $src) { Copy-Item $src $bin }
    }
    # Mesa's per-app deployment uses Windows DLL redirection for opengl32.
    New-Item -ItemType File "$bin/tatra.exe.local" | Out-Null
    $smokeLog = "$env:TATRA_EVIDENCE/$lane-selector.log"
    $smoke = Start-Process "$bin/tatra.exe" -WorkingDirectory $bin -ArgumentList "--headless --audio-driver Dummy --log-file `"$smokeLog`" --script res://lab/tests/selector.gd" -PassThru
    if (!$smoke.WaitForExit(90000)) { $smoke.Kill() }
    if (Test-Path $smokeLog) { Get-Content $smokeLog | Select-Object -Last 8 }
    if ($smoke.ExitCode -ne 0) { $failures += "$lane headless selector failed" }
    $mode = if ($lane -eq 'original') { '--original' } else { '--terrain3d' }
    $log = "$env:TATRA_EVIDENCE/$lane.log"
    $app = Start-Process "$bin/tatra.exe" -WorkingDirectory $bin -ArgumentList "--verbose --audio-driver Dummy --rendering-driver opengl3 --resolution 640x360 --log-file `"$log`" -- $mode --benchmark" -PassThru
    if (!$app.WaitForExit(240000)) {
        $failures += "$lane runtime timeout (window: $($app.MainWindowTitle))"
        $app.Kill()
    }
    if (Test-Path $log) { Get-Content $log | Select-Object -Last 30 }
    if ($app.ExitCode -ne 0 -or !(Test-Path "$env:TATRA_EVIDENCE/$lane.json")) {
        $failures += "$lane rendered benchmark failed"
    } else {
        Get-Content "$env:TATRA_EVIDENCE/$lane.json" -Raw
    }
}
if ($failures.Count) { throw ($failures -join ", ") }
$a = Get-Content "$env:TATRA_EVIDENCE/original.json" -Raw | ConvertFrom-Json
$b = Get-Content "$env:TATRA_EVIDENCE/native.json" -Raw | ConvertFrom-Json
if ($a.poses_sha256 -ne $b.poses_sha256 -or $a.camera_transform -ne $b.camera_transform) { throw 'A/B route traces diverged' }
