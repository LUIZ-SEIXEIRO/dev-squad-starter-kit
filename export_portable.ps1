<#
.SYNOPSIS
    Empacota o projeto de forma portatil (.zip) para levar para outro equipamento Windows.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\export_portable.ps1
#>
param([string]$OutputZip = "")

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ProjectDir = (Get-Location).Path
$FolderName = Split-Path -Leaf $ProjectDir
if (-not $OutputZip) {
    $Stamp = (Get-Date).ToString("yyyyMMdd-HHmm")
    $OutputZip = Join-Path (Split-Path -Parent $ProjectDir) "$FolderName-portable-$Stamp.zip"
}

$ExcludeDirs = @(".venv", "venv", "node_modules", "__pycache__", ".pytest_cache", ".ruff_cache", "dist", "build", ".git")
$ExcludeFiles = @(".env", "app_local.db")

$TempStage = Join-Path ([System.IO.Path]::GetTempPath()) ("portable_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $TempStage -Force | Out-Null

try {
    Get-ChildItem -Path $ProjectDir -Force | ForEach-Object {
        if ($_.PSIsContainer -and ($ExcludeDirs -contains $_.Name)) { return }
        if (-not $_.PSIsContainer -and ($ExcludeFiles -contains $_.Name)) { return }
        Copy-Item -Path $_.FullName -Destination (Join-Path $TempStage $_.Name) -Recurse -Force
    }
    $RtCopy = Join-Path $TempStage "local_runtime.json"
    if (Test-Path $RtCopy) { Remove-Item $RtCopy -Force }
    if (Test-Path $OutputZip) { Remove-Item $OutputZip -Force }
    Compress-Archive -Path (Join-Path $TempStage "*") -DestinationPath $OutputZip -CompressionLevel Optimal
    Write-Host "`nPacote portatil gerado em: $OutputZip" -ForegroundColor Green
} finally {
    if (Test-Path $TempStage) { Remove-Item $TempStage -Recurse -Force }
}
