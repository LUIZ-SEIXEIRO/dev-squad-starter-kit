<#
.SYNOPSIS
    Faz varredura de hardware no Windows (CPU, RAM, GPU/VRAM, discos e runtimes instalados)
    e gera/atualiza o manifesto local_runtime.json com o perfil ideal de economia de tokens.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\hw_probe.ps1
#>
param(
    [string]$OutputFile = "local_runtime.json",
    [string]$RemoteEndpoint = ""
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$Os = Get-CimInstance Win32_OperatingSystem
$RamTotalGB = [math]::Round(($Os.TotalVisibleMemorySize / 1MB), 1)
$RamFreeGB = [math]::Round(($Os.FreePhysicalMemory / 1MB), 1)

$Gpus = Get-CimInstance Win32_VideoController | ForEach-Object {
    $vramGB = if ($_.AdapterRAM) { [math]::Round(($_.AdapterRAM / 1GB), 1) } else { 0 }
    [PSCustomObject]@{
        name = $_.Name
        vram_gb = $vramGB
        is_dedicated = ($_.Name -match "NVIDIA|Radeon RX|RTX|GTX|Arc")
    }
}
$HasDedicatedGpu = ($Gpus | Where-Object { $_.is_dedicated -and $_.vram_gb -ge 6 } | Measure-Object).Count -gt 0

$Drives = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
    [PSCustomObject]@{
        drive = $_.DeviceID
        free_gb = [math]::Round(($_.FreeSpace / 1GB), 1)
        total_gb = [math]::Round(($_.Size / 1GB), 1)
    }
}
$SecondaryDrive = $Drives | Where-Object { $_.drive -ne "C:" -and $_.free_gb -ge 15 } | Sort-Object free_gb -Descending | Select-Object -First 1
$PreferredDrive = if ($SecondaryDrive) { $SecondaryDrive.drive } else { ($Drives | Sort-Object free_gb -Descending | Select-Object -First 1).drive }

$RemoteReachable = $false
if ($RemoteEndpoint) {
    try {
        $null = Invoke-WebRequest -Uri $RemoteEndpoint -TimeoutSec 3 -UseBasicParsing
        $RemoteReachable = $true
    } catch {
        $RemoteReachable = $false
    }
}

$Profile = "leve"
$SuggestedModels = @()
if ($HasDedicatedGpu -or $RemoteReachable) {
    $Profile = "acelerado"
    $SuggestedModels = @("qwen2.5-coder:7b", "qwen2.5-coder:14b")
} elseif ($RamTotalGB -ge 28) {
    $Profile = "hibrido_leve"
    $SuggestedModels = @("qwen2.5-coder:3b")
} else {
    $Profile = "leve"
    $SuggestedModels = @()
}

$ExistingManifest = $null
if (Test-Path $OutputFile) {
    try { $ExistingManifest = Get-Content $OutputFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch {}
}

$ToolsCheck = @("python", "node", "git", "gh", "ollama", "docker", "winget", "rg")
$DetectedRuntimes = @{}
foreach ($t in $ToolsCheck) {
    $cmd = Get-Command $t -ErrorAction SilentlyContinue
    if ($ExistingManifest -and $ExistingManifest.runtimes -and $ExistingManifest.runtimes.PSObject.Properties[$t]) {
        $DetectedRuntimes[$t] = $ExistingManifest.runtimes.$t
        $DetectedRuntimes[$t].present = [bool]$cmd
    } else {
        $DetectedRuntimes[$t] = @{
            present = [bool]$cmd
            preexisting = [bool]$cmd
            installed_by_project = $false
        }
    }
}

$Manifest = [ordered]@{
    schema_version = "3.0"
    probed_at = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    hostname = $env:COMPUTERNAME
    recommended_profile = $Profile
    suggested_local_models = $SuggestedModels
    remote_endpoint = $RemoteEndpoint
    remote_reachable = $RemoteReachable
    hardware = [ordered]@{
        cpu = $Cpu.Name.Trim()
        cores = $Cpu.NumberOfCores
        logical_processors = $Cpu.NumberOfLogicalProcessors
        ram_total_gb = $RamTotalGB
        ram_free_gb = $RamFreeGB
        has_dedicated_gpu = $HasDedicatedGpu
        gpus = $Gpus
        drives = $Drives
        preferred_cache_drive = $PreferredDrive
    }
    runtimes = $DetectedRuntimes
    project_ollama_models = if ($ExistingManifest -and $ExistingManifest.project_ollama_models) { $ExistingManifest.project_ollama_models } else { @() }
}

$Manifest | ConvertTo-Json -Depth 6 | Set-Content -Path $OutputFile -Encoding UTF8

Write-Host "`n=== Hardware Probe Concluido ($env:COMPUTERNAME) ===" -ForegroundColor Cyan
Write-Host "CPU: $($Cpu.Name.Trim()) | RAM: $RamTotalGB GB ($RamFreeGB GB livre)"
Write-Host "GPU Dedicada (>=6GB): $HasDedicatedGpu | Disco preferencial p/ cache: $PreferredDrive"
Write-Host "Perfil Recomendado: $Profile" -ForegroundColor Green
Write-Host "Manifesto salvo em: $OutputFile`n"
