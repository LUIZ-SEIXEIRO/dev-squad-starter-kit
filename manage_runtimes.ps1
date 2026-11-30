<#
.SYNOPSIS
    Instala ou desinstala instancias necessarias ao projeto (Python, Node, Git, GitHub CLI gh, Ollama e modelos)
    rastreando no local_runtime.json o que foi instalado pelo projeto vs. o que ja existia na maquina.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\manage_runtimes.ps1 -Action status
    powershell -ExecutionPolicy Bypass -File .\manage_runtimes.ps1 -Action install -Tools git,gh,python -DryRun
#>
param(
    [ValidateSet("status", "install", "uninstall")]
    [string]$Action = "status",
    [string[]]$Tools = @(),
    [string]$OllamaModel = "",
    [string]$ManifestPath = "local_runtime.json",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$WingetMap = @{
    "python" = "Python.Python.3.12"
    "node"   = "OpenJS.NodeJS.LTS"
    "git"    = "Git.Git"
    "gh"     = "GitHub.cli"
    "ollama" = "Ollama.Ollama"
    "rg"     = "BurntSushi.ripgrep.MSVC"
}

if (-not (Test-Path $ManifestPath)) {
    & (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "hw_probe.ps1") -OutputFile $ManifestPath
}

$Manifest = Get-Content $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

if ($Action -eq "status") {
    Write-Host "`n=== Status das Instancias do Projeto ===" -ForegroundColor Cyan
    foreach ($prop in $Manifest.runtimes.PSObject.Properties) {
        $v = $prop.Value
        $origin = if ($v.installed_by_project) { "instalado pelo projeto" } elseif ($v.preexisting) { "ja existia na maquina" } else { "ausente" }
        Write-Host (" - {0,-10} | presente: {1,-5} | origem: {2}" -f $prop.Name, $v.present, $origin)
    }
    if ($Manifest.project_ollama_models.Count -gt 0) {
        Write-Host "Modelos Ollama do projeto: $($Manifest.project_ollama_models -join ', ')" -ForegroundColor Yellow
    }
    exit 0
}

$WingetCmd = Get-Command winget -ErrorAction SilentlyContinue
if (-not $WingetCmd -and $Tools.Count -gt 0) {
    Write-Error "winget nao encontrado neste Windows. Instale o App Installer na Microsoft Store ou instale os runtimes manualmente."
}

if ($Action -eq "install") {
    foreach ($t in $Tools) {
        $key = $t.ToLower()
        if (-not $WingetMap.ContainsKey($key)) {
            Write-Warning "Ferramenta nao mapeada para instalacao automatica: $t"
            continue
        }
        if (Get-Command $key -ErrorAction SilentlyContinue) {
            Write-Host "[OK] $key ja esta disponivel na maquina (protegido contra desinstalacao)." -ForegroundColor Green
            continue
        }
        $pkgId = $WingetMap[$key]
        if ($DryRun) {
            Write-Host "[DRY-RUN] Instalaria $key via: winget install --id $pkgId -e --accept-source-agreements --accept-package-agreements" -ForegroundColor Yellow
        } else {
            Write-Host "[INSTALANDO] $key ($pkgId)..." -ForegroundColor Cyan
            winget install --id $pkgId -e --accept-source-agreements --accept-package-agreements
            if (-not $Manifest.runtimes.PSObject.Properties[$key]) {
                $Manifest.runtimes | Add-Member -NotePropertyName $key -NotePropertyValue ([PSCustomObject]@{ present = $true; preexisting = $false; installed_by_project = $true })
            } else {
                $Manifest.runtimes.$key.present = $true
                $Manifest.runtimes.$key.preexisting = $false
                $Manifest.runtimes.$key.installed_by_project = $true
            }
        }
    }

    if ($OllamaModel) {
        $prefDrive = $Manifest.hardware.preferred_cache_drive
        $modelsDir = Join-Path ($prefDrive + "\") "dev-squad-ollama-models"
        if ($DryRun) {
            Write-Host "[DRY-RUN] Baixaria modelo Ollama '$OllamaModel' com OLLAMA_MODELS=$modelsDir" -ForegroundColor Yellow
        } else {
            New-Item -ItemType Directory -Path $modelsDir -Force | Out-Null
            $env:OLLAMA_MODELS = $modelsDir
            ollama pull $OllamaModel
            $models = @($Manifest.project_ollama_models)
            if ($models -notcontains $OllamaModel) {
                $models += $OllamaModel
                $Manifest.project_ollama_models = $models
            }
        }
    }
}

if ($Action -eq "uninstall") {
    if ($OllamaModel) {
        if ($DryRun) {
            Write-Host "[DRY-RUN] Removeria modelo Ollama: $OllamaModel" -ForegroundColor Yellow
        } else {
            if (Get-Command ollama -ErrorAction SilentlyContinue) { ollama rm $OllamaModel }
            $Manifest.project_ollama_models = @($Manifest.project_ollama_models | Where-Object { $_ -ne $OllamaModel })
        }
    }
    foreach ($t in $Tools) {
        $key = $t.ToLower()
        if (-not $WingetMap.ContainsKey($key)) { continue }
        $entry = $Manifest.runtimes.$key
        if (-not $entry -or -not $entry.installed_by_project) {
            Write-Warning "[PROTEGIDO] '$key' ja existia antes do projeto. Desinstalacao ignorada por seguranca."
            continue
        }
        $pkgId = $WingetMap[$key]
        if ($DryRun) {
            Write-Host "[DRY-RUN] Desinstalaria $key via: winget uninstall --id $pkgId -e" -ForegroundColor Yellow
        } else {
            winget uninstall --id $pkgId -e
            $Manifest.runtimes.$key.present = $false
            $Manifest.runtimes.$key.installed_by_project = $false
        }
    }
}

if (-not $DryRun) {
    $Manifest | ConvertTo-Json -Depth 6 | Set-Content -Path $ManifestPath -Encoding UTF8
}
