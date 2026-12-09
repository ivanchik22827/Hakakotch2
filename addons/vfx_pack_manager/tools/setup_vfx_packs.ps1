param(
    [string]$Archive = "",
    [string]$Url = "",
    [switch]$Force
)

$ErrorActionPreference = "Stop"

function Find-ProjectRoot([string]$start) {
    $cursor = (Resolve-Path $start).Path
    while ($true) {
        if (Test-Path (Join-Path $cursor "project.godot")) {
            return $cursor
        }
        $parent = Split-Path -Parent $cursor
        if ([string]::IsNullOrEmpty($parent) -or $parent -eq $cursor) {
            break
        }
        $cursor = $parent
    }
    return $null
}

$projectRoot = Find-ProjectRoot $PSScriptRoot
if ([string]::IsNullOrEmpty($projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
}
$target = Join-Path $projectRoot "addons\vfx_pack_manager\packs"

if ((Test-Path $target) -and -not $Force) {
    Write-Host "VFX packs are already installed:"
    Write-Host "  $target"
    Write-Host "Use -Force to replace them."
    exit 0
}

$tempRoot = Join-Path $env:TEMP ("vfx_pack_manager_" + [guid]::NewGuid().ToString("N"))
$zipPath = $Archive

try {
    if ([string]::IsNullOrWhiteSpace($zipPath) -and -not [string]::IsNullOrWhiteSpace($Url)) {
        New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null
        $zipPath = Join-Path $tempRoot "VFX_Pack_Manager.zip"
        Write-Host "Downloading $Url ..."
        Invoke-WebRequest -Uri $Url -OutFile $zipPath
    }

    if ([string]::IsNullOrWhiteSpace($zipPath)) {
        $candidates = @(
            (Join-Path $projectRoot "..\dist\VFX_Package_v0.1.0.zip"),
            (Join-Path $projectRoot "VFX_Package_v0.1.0.zip"),
            (Join-Path $projectRoot "..\VFX_Package_v0.1.0.zip"),
            (Join-Path $projectRoot "..\dist\VFX_Pack_Manager_v0.1.0.zip"),
            (Join-Path $projectRoot "VFX_Pack_Manager_v0.1.0.zip"),
            (Join-Path $projectRoot "..\VFX_Pack_Manager_v0.1.0.zip")
        )
        $zipPath = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    }

    if ([string]::IsNullOrWhiteSpace($zipPath) -or -not (Test-Path $zipPath)) {
        throw "Archive not found. Pass -Archive <path-to-zip> or -Url <download-url>."
    }

    Write-Host "Extracting $zipPath ..."
    New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null
    Expand-Archive -Path $zipPath -DestinationPath $tempRoot -Force

    $sourcePacks = Get-ChildItem -Path $tempRoot -Recurse -Directory -Filter "packs" |
        Where-Object { $_.FullName -match "addons[\\/]vfx_pack_manager[\\/]packs$" } |
        Select-Object -First 1

    if ($null -eq $sourcePacks) {
        $sourcePacks = Get-ChildItem -Path $tempRoot -Directory -Filter "packs" -ErrorAction SilentlyContinue |
            Select-Object -First 1
    }

    if ($null -eq $sourcePacks) {
        throw "Could not find packs inside the archive."
    }

    if (Test-Path $target) {
        Remove-Item $target -Recurse -Force
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
    Copy-Item $sourcePacks.FullName $target -Recurse -Force

    $count = (Get-ChildItem $target -Recurse -File | Measure-Object).Count
    Write-Host "Installed $count pack files into:"
    Write-Host "  $target"
    Write-Host "The packs are ignored by Git; baked effects live in res://vfx_baked/."
}
finally {
    if (Test-Path $tempRoot) {
        Remove-Item $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
