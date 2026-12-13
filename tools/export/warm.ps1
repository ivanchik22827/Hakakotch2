# PowerShell 7.4+. Run from an imported project. Only the disposable staging copy gets the plugin.
param(
    [Parameter(Mandatory)] [string] $Godot,
    [Parameter(Mandatory)] [string] $Output
)
$ErrorActionPreference = "Stop"
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$engine = (Resolve-Path -LiteralPath $Godot).Path
$build = [IO.Path]::GetFullPath($Output)
if ($build.StartsWith($root + "\", [StringComparison]::OrdinalIgnoreCase) -or (Test-Path -LiteralPath $build)) {
    throw "Choose a new output directory outside the project"
}
$stage = Join-Path $build "stage"
$profileDir = Join-Path $build "runprofile"
$cache = "$profileDir/Godot/app_userdata/hackaton-game/shader_cache"
New-Item -ItemType Directory -Path $stage,$profileDir,"$build/first","$build/release" | Out-Null
python "$PSScriptRoot/refresh.py" --check --godot $engine
if ($LASTEXITCODE) { throw "Import the project and refresh export roots first" }
robocopy $root $stage /E /XD .git shader_cache "$root/.godot/editor" /NFL /NDL /NJH /NP /MT:6
if ($LASTEXITCODE -ge 8) { throw "Copy failed" }

function Invoke-StorkStep([string] $Name, [string] $Arguments, [hashtable] $Variables) {
    $process = Start-Process -FilePath $engine -WorkingDirectory $stage -WindowStyle Hidden -PassThru -Environment $Variables -ArgumentList $Arguments -RedirectStandardOutput "$build/$Name.log" -RedirectStandardError "$build/$Name.err"
    if (!$process.WaitForExit(600000)) { $process.Kill(); throw "Timeout in $Name" }
    if ($process.ExitCode -ne 0 -or (Select-String -Quiet -Path "$build/$Name.err" -Pattern 'SCRIPT ERROR|SHADER ERROR|^ERROR: (?!.*still in use at exit)')) {
        throw "Check $build/$Name.err"
    }
}
Invoke-StorkStep first '--headless --export-release "Windows Compact" "../first/Game.exe"' @{ STORK_SHADER_CACHE = "" }
Invoke-StorkStep route "--main-pack `"$build/first/Game.pck`" --audio-driver Dummy --windowed --resolution 1920x1080 --disable-vsync --max-fps 60 --script `"$PSScriptRoot/route.gd`"" @{ APPDATA = $profileDir; STORK_TEST_PROFILE = $profileDir }
if (!(Select-String -Quiet -Path "$build/route.log" -Pattern "ROUTE_COMPLETE")) { throw "Route failed" }
# These optional views are not opened during the transition benchmark.
foreach ($scene in @("framed/signal_framed", "framed/biology_framed", "framed/separator_framed",
                     "framed/electricity_framed", "standalone/earth_contact")) {
    $id = $scene.Split("/")[-1]
    Invoke-StorkStep $id "--main-pack `"$build/first/Game.pck`" --audio-driver Dummy --windowed --resolution 1280x720 --fixed-fps 60 --quit-after 90 res://chapters/marina/$scene.tscn" @{ APPDATA = $profileDir }
}
Copy-Item -LiteralPath "$PSScriptRoot/warm_cache" -Destination "$stage/addons/" -Recurse
$cfg = "$stage/project.godot"
$project = Get-Content -LiteralPath $cfg -Raw
$project.Replace('enabled=PackedStringArray("res://addons/godot_ai/plugin.cfg"', 'enabled=PackedStringArray("res://addons/warm_cache/plugin.cfg", "res://addons/godot_ai/plugin.cfg"') | Set-Content -LiteralPath $cfg -NoNewline -Encoding utf8NoBOM
Invoke-StorkStep release '--headless --export-release "Windows Compact" "../release/Game.exe"' @{ STORK_SHADER_CACHE = $cache }
if (!(Select-String -Quiet -Path "$build/release.log" -Pattern 'Warmed D3D12 variants: [1-9]')) { throw "No shader cache packed" }
Get-ChildItem -LiteralPath "$build/release" | Select-Object Name,Length
