# SPDX-License-Identifier: BSD-3-Clause
# Copyright (c) 2026 The H Project Contributors
#
# Install hlnnt on Windows into %LOCALAPPDATA%\Programs\hlnnt\bin
# (or C:\Program Files\hlnnt\bin with -System) and add it to PATH.
#
# Remote usage:
#   irm https://raw.githubusercontent.com/hlangdev/hlnnt/main/scripts/install.ps1 | iex
# Local checkout usage:
#   .\scripts\install.ps1 -Local [-System] [-Prefix DIR]

[CmdletBinding()]
param(
    [switch]$System,
    [string]$Prefix,
    [switch]$Local,
    [switch]$FromSource,
    [string]$Version = "latest"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Repo = if ($env:HLNNT_REPO) { $env:HLNNT_REPO } else { "hlangdev/hlnnt" }
if ($Version -eq "latest" -and $env:HLNNT_VERSION) {
    $Version = $env:HLNNT_VERSION
}
if ($Local) {
    $FromSource = $true
}

if ([string]::IsNullOrWhiteSpace($Prefix)) {
    if ($System) {
        $ProgramFilesRoot = if ($env:ProgramFiles) { $env:ProgramFiles } else { "C:\Program Files" }
        $Prefix = Join-Path $ProgramFilesRoot "hlnnt"
    } else {
        $LocalAppDataRoot = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $HOME "AppData\Local" }
        $Prefix = Join-Path $LocalAppDataRoot "Programs\hlnnt"
    }
}
$BinDir = Join-Path $Prefix "bin"

function Assert-ZipArchiveSafe {
    param(
        [Parameter(Mandatory = $true)][string]$ZipPath,
        [Parameter(Mandatory = $true)][string]$DestinationDir
    )

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $destFull = [System.IO.Path]::GetFullPath($DestinationDir)
    if (-not $destFull.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $destFull = $destFull + [System.IO.Path]::DirectorySeparatorChar
    }

    $archive = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        foreach ($entry in $archive.Entries) {
            $entryName = $entry.FullName
            if ([string]::IsNullOrEmpty($entryName)) {
                continue
            }
            if ([System.IO.Path]::IsPathRooted($entryName) -or $entryName.StartsWith("/") -or $entryName.StartsWith("\")) {
                throw "Unsafe rooted path in archive: $entryName"
            }
            $candidate = [System.IO.Path]::GetFullPath((Join-Path $DestinationDir $entryName))
            if (-not $candidate.StartsWith($destFull, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw "Unsafe path traversal detected in archive: $entryName"
            }
        }
    } finally {
        $archive.Dispose()
    }
}

function Expand-ZipSafe {
    param(
        [Parameter(Mandatory = $true)][string]$ZipPath,
        [Parameter(Mandatory = $true)][string]$DestinationDir
    )

    New-Item -ItemType Directory -Path $DestinationDir -Force | Out-Null
    Assert-ZipArchiveSafe -ZipPath $ZipPath -DestinationDir $DestinationDir
    Expand-Archive -Path $ZipPath -DestinationPath $DestinationDir -Force
}

function Add-ToPathClean {
    param(
        [Parameter(Mandatory = $true)][string]$DirToAdd,
        [Parameter(Mandatory = $true)][string]$Scope
    )

    $normalizedTarget = $DirToAdd.Trim().TrimEnd('\', '/')
    $currentPath = [Environment]::GetEnvironmentVariable("Path", $Scope)
    $entries = @()
    if (-not [string]::IsNullOrEmpty($currentPath)) {
        $entries = $currentPath.Split(';') | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    }

    $alreadyPresent = $false
    foreach ($entry in $entries) {
        if ($entry.Trim().TrimEnd('\', '/').Equals($normalizedTarget, [System.StringComparison]::OrdinalIgnoreCase)) {
            $alreadyPresent = $true
            break
        }
    }

    if (-not $alreadyPresent) {
        $updated = if ($entries.Count -gt 0) { ($entries + $DirToAdd) -join ';' } else { $DirToAdd }
        [Environment]::SetEnvironmentVariable("Path", $updated, $Scope)
    }

    $sessionEntries = @()
    if (-not [string]::IsNullOrEmpty($env:Path)) {
        $sessionEntries = $env:Path.Split(';') | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    }
    $inSession = $false
    foreach ($entry in $sessionEntries) {
        if ($entry.Trim().TrimEnd('\', '/').Equals($normalizedTarget, [System.StringComparison]::OrdinalIgnoreCase)) {
            $inSession = $true
            break
        }
    }
    if (-not $inSession) {
        $env:Path = if ([string]::IsNullOrEmpty($env:Path)) { $DirToAdd } else { "$env:Path;$DirToAdd" }
    }
}

$WorkDir = Join-Path ([System.IO.Path]::GetTempPath()) ("hlnnt-install-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null

try {
    $Installed = $false

    if (-not $FromSource) {
        $Tag = ""
        if ($Version -eq "latest") {
            try {
                $rel = Invoke-RestMethod -UseBasicParsing -Uri "https://api.github.com/repos/$Repo/releases/latest"
                if ($rel -and $rel.tag_name) {
                    $Tag = [string]$rel.tag_name
                }
            } catch {
                $Tag = ""
            }
        } else {
            $Tag = if ($Version.StartsWith("v")) { $Version } else { "v$Version" }
        }

        if (-not [string]::IsNullOrWhiteSpace($Tag)) {
            $Ver = $Tag.TrimStart("v")
            $ArchiveName = "hlnnt-$Ver-windows-x86_64.zip"
            $BaseUrl = "https://github.com/$Repo/releases/download/$Tag"
            $ZipPath = Join-Path $WorkDir $ArchiveName
            $SumsPath = Join-Path $WorkDir "SHA256SUMS.txt"

            try {
                Write-Host "Downloading $ArchiveName ($Tag)..."
                Invoke-WebRequest -UseBasicParsing -Uri "$BaseUrl/$ArchiveName" -OutFile $ZipPath

                try {
                    Invoke-WebRequest -UseBasicParsing -Uri "$BaseUrl/SHA256SUMS.txt" -OutFile $SumsPath
                    $expected = ""
                    foreach ($line in (Get-Content -Path $SumsPath)) {
                        $parts = $line.Trim() -split '\s+'
                        if ($parts.Length -ge 2) {
                            $fname = $parts[1].TrimStart('*')
                            if ($fname -eq $ArchiveName) {
                                $expected = $parts[0].ToLowerInvariant()
                                break
                            }
                        }
                    }
                    if (-not [string]::IsNullOrWhiteSpace($expected)) {
                        $actual = (Get-FileHash -Algorithm SHA256 -Path $ZipPath).Hash.ToLowerInvariant()
                        if ($actual -ne $expected) {
                            throw "SHA-256 mismatch for $ArchiveName (expected $expected, got $actual)"
                        }
                        Write-Host "Verified SHA-256 for $ArchiveName."
                    }
                } catch [System.Net.WebException] {
                    # No SHA256SUMS.txt published for this tag
                }

                $ExtractDir = Join-Path $WorkDir "extract"
                Expand-ZipSafe -ZipPath $ZipPath -DestinationDir $ExtractDir
                $Exe = Get-ChildItem -Path $ExtractDir -Recurse -Filter "hlnnt.exe" | Select-Object -First 1
                if ($Exe) {
                    New-Item -ItemType Directory -Path $BinDir -Force | Out-Null
                    Copy-Item -Path $Exe.FullName -Destination (Join-Path $BinDir "hlnnt.exe") -Force
                    $Installed = $true
                }
            } catch {
                Write-Host "No prebuilt Windows archive available for $Tag; falling back to source build..."
            }
        }
    }

    if (-not $Installed) {
        $hlcCmd = Get-Command hlc -ErrorAction SilentlyContinue
        if (-not $hlcCmd) {
            throw "No prebuilt Windows archive was found and 'hlc' is not in PATH. Install the H toolchain from https://h-lang.dev and re-run."
        }

        $SrcDir = ""
        if ($Local) {
            if ((Test-Path ".\h.toml") -and (Test-Path ".\src\main.hln")) {
                $SrcDir = (Get-Location).Path
            } else {
                throw "-Local must be run from the hlnnt repository root."
            }
        } else {
            $SrcZip = Join-Path $WorkDir "source.zip"
            Write-Host "Downloading $Repo source archive..."
            Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/$Repo/archive/refs/heads/main.zip" -OutFile $SrcZip
            $SrcExtract = Join-Path $WorkDir "src"
            Expand-ZipSafe -ZipPath $SrcZip -DestinationDir $SrcExtract
            $TopDir = Get-ChildItem -Path $SrcExtract -Directory | Select-Object -First 1
            if (-not $TopDir) {
                throw "Failed to unpack source archive."
            }
            $SrcDir = $TopDir.FullName
        }

        Push-Location $SrcDir
        try {
            $hlpkgCmd = Get-Command hlpkg -ErrorAction SilentlyContinue
            if ($hlpkgCmd) {
                & hlpkg sync
                if ($LASTEXITCODE -ne 0) { throw "hlpkg sync failed" }
            }
            New-Item -ItemType Directory -Path "build" -Force | Out-Null
            & hlc build -O3 -o "build\hlnnt.exe"
            if ($LASTEXITCODE -ne 0) { throw "hlc build failed" }
        } finally {
            Pop-Location
        }

        New-Item -ItemType Directory -Path $BinDir -Force | Out-Null
        Copy-Item -Path (Join-Path $SrcDir "build\hlnnt.exe") -Destination (Join-Path $BinDir "hlnnt.exe") -Force
    }

    $Scope = if ($System) { "Machine" } else { "User" }
    Add-ToPathClean -DirToAdd $BinDir -Scope $Scope

    Write-Host "Installed hlnnt to $(Join-Path $BinDir 'hlnnt.exe')"
    Write-Host "Quick start:"
    Write-Host "  hlnnt gpu"
    Write-Host "  hlnnt info --task sorting"
    Write-Host "  hlnnt compare --task sorting --device auto --steps 1000 --svg sorting.svg"
} finally {
    if (Test-Path $WorkDir) {
        Remove-Item -Recurse -Force $WorkDir
    }
}
