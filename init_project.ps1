<#
.SYNOPSIS
    Inicializa projeto isolado no Windows com varredura de hardware, SQLite de contexto,
    gate de aceite local e GitHub Actions, instrucoes para o GitHub Copilot e branch main protegida.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\init_project.ps1 -ProjectCode "APP-01" -ProjectName "Meu Projeto" -Mode "Agnostico"
#>
param(
    [string]$ProjectCode = "",
    [string]$ProjectName = "",
    [ValidateSet("Agnostico", "SP-Aguas")]
    [string]$Mode = "Agnostico",
    [string]$TargetRoot = ".",
    [string]$RemoteEndpoint = ""
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

if (-not $ProjectCode) { $ProjectCode = Read-Host "Codigo do projeto (ex.: SPA-2026-01 ou APP-01)" }
if (-not $ProjectName) { $ProjectName = Read-Host "Nome curto do projeto" }

$SafeSlug = ($ProjectCode + "-" + $ProjectName).ToLower() -replace '[^a-z0-9]+', '-' -replace '^-|-$', ''
$ProjectDir = Join-Path (Resolve-Path $TargetRoot) $SafeSlug
$StarterDir = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "`n[1/5] Criando estrutura isolada em: $ProjectDir" -ForegroundColor Cyan
$SubDirs = @("01-discovery", "02-arquitetura", "03-contratos", "04-src", "05-testes", "06-docs", ".github\workflows")
New-Item -ItemType Directory -Path $ProjectDir -Force | Out-Null
foreach ($dir in $SubDirs) {
    New-Item -ItemType Directory -Path (Join-Path $ProjectDir $dir) -Force | Out-Null
}

Write-Host "[2/5] Copiando scripts, banco SQLite, GitHub Actions e instrucoes Copilot" -ForegroundColor Cyan
$FilesToCopy = @(
    "schema.sql",
    "context_cli.py",
    "hw_probe.ps1",
    "manage_runtimes.ps1",
    "acceptance_gate.ps1",
    "teardown_project.ps1",
    "export_portable.ps1",
    "CHANGELOG.md",
    ".env.example",
    ".gitignore"
)
foreach ($f in $FilesToCopy) {
    Copy-Item (Join-Path $StarterDir $f) (Join-Path $ProjectDir $f) -Force
}
Copy-Item (Join-Path $StarterDir "contracts\api_v1.json") (Join-Path $ProjectDir "03-contratos\api_v1.json") -Force
Copy-Item (Join-Path $StarterDir ".github\workflows\acceptance-gate.yml") (Join-Path $ProjectDir ".github\workflows\acceptance-gate.yml") -Force
Copy-Item (Join-Path $StarterDir ".github\copilot-instructions.md") (Join-Path $ProjectDir ".github\copilot-instructions.md") -Force

$AgentsContent = (Get-Content (Join-Path $StarterDir "AGENTS.md") -Raw -Encoding UTF8).Replace("{{PROJECT_CODE}}", $ProjectCode).Replace("{{PROJECT_NAME}}", $ProjectName).Replace("{{PROJECT_MODE}}", $Mode)
Set-Content -Path (Join-Path $ProjectDir "AGENTS.md") -Value $AgentsContent -Encoding UTF8

$ProjectReadme = "# $ProjectCode - $ProjectName`n`nProjeto gerenciado pela Dev Squad Multiagente (modo: $Mode).`n`n## Como rodar no Windows`n`n1. Conferir hardware e instancias: `.\manage_runtimes.ps1 -Action status``n2. Consultar contexto minimo: `python context_cli.py snapshot``n3. Validar antes de subir para o GitHub: `.\acceptance_gate.ps1``n"
Set-Content -Path (Join-Path $ProjectDir "README.md") -Value $ProjectReadme -Encoding UTF8

Write-Host "[3/5] Executando varredura de hardware (hw_probe.ps1)" -ForegroundColor Cyan
Push-Location $ProjectDir
try { & ".\hw_probe.ps1" -RemoteEndpoint $RemoteEndpoint } finally { Pop-Location }

Write-Host "[4/5] Inicializando banco SQLite de contexto (project_context.db)" -ForegroundColor Cyan
$PythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $PythonCmd) { $PythonCmd = Get-Command py -ErrorAction SilentlyContinue }
if ($PythonCmd) {
    Push-Location $ProjectDir
    try { & $PythonCmd.Source "context_cli.py" "init" } finally { Pop-Location }
}

Write-Host "[5/5] Inicializando Git com branch padrao main" -ForegroundColor Cyan
if ((Get-Command git -ErrorAction SilentlyContinue) -and -not (Test-Path (Join-Path $ProjectDir ".git"))) {
    Push-Location $ProjectDir
    try {
        git init -b main | Out-Null
    } finally {
        Pop-Location
    }
    Write-Host "Git inicializado na branch 'main'. Crie uma branch feat/ antes de codar." -ForegroundColor Green
}

Write-Host "`nProjeto pronto em: $ProjectDir" -ForegroundColor Green
Write-Host "Para conectar ao GitHub: entre na pasta e rode 'gh repo create $SafeSlug --private --source=. --push'." -ForegroundColor Yellow
