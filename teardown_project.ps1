<#
.SYNOPSIS
    Limpeza completa ao encerrar o projeto, preservando codigo, docs, project_context.db e licoes.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\teardown_project.ps1 -DryRun
#>
param(
    [switch]$RemoveProjectRuntimes,
    [switch]$DryRun,
    [string]$ManifestPath = "local_runtime.json"
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ProjectDir = (Get-Location).Path
$CleanTargets = @(".venv", "venv", "node_modules", "__pycache__", ".pytest_cache", ".ruff_cache", "dist", "build")

Write-Host "`n=== Teardown Limpo do Projeto ($ProjectDir) ===" -ForegroundColor Cyan
foreach ($target in $CleanTargets) {
    $full = Join-Path $ProjectDir $target
    if (Test-Path $full) {
        if ($DryRun) { Write-Host "[DRY-RUN] Removeria: $full" -ForegroundColor Yellow }
        else { Remove-Item -Path $full -Recurse -Force; Write-Host "[REMOVIDO] $target" -ForegroundColor Green }
    }
}

if (Test-Path $ManifestPath) {
    $Manifest = Get-Content $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $ManageScript = Join-Path $ProjectDir "manage_runtimes.ps1"
    foreach ($m in @($Manifest.project_ollama_models)) {
        if ($m) {
            if ($DryRun) { Write-Host "[DRY-RUN] Removeria modelo Ollama: $m" -ForegroundColor Yellow }
            elseif (Test-Path $ManageScript) { & $ManageScript -Action uninstall -OllamaModel $m -ManifestPath $ManifestPath }
        }
    }
    if ($RemoveProjectRuntimes) {
        $ToUninstall = @()
        foreach ($prop in $Manifest.runtimes.PSObject.Properties) {
            if ($prop.Value.installed_by_project -eq $true) { $ToUninstall += $prop.Name }
        }
        if ($ToUninstall.Count -gt 0 -and (Test-Path $ManageScript)) {
            if ($DryRun) { Write-Host "[DRY-RUN] Desinstalaria runtimes do projeto: $($ToUninstall -join ', ')" -ForegroundColor Yellow }
            else { & $ManageScript -Action uninstall -Tools $ToUninstall -ManifestPath $ManifestPath }
        }
    }
}
Write-Host "`nPreservados intactos: codigo, README/CHANGELOG, .github/, project_context.db e licoes." -ForegroundColor Green
