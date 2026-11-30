<#
.SYNOPSIS
    Publica todo o Dev Squad Starter Kit v3 (incluindo README completo, GitHub Actions e instrucoes Copilot)
    em um novo repositorio PRIVADO na sua conta do GitHub em 1 comando.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\publish_to_github.ps1
    powershell -ExecutionPolicy Bypass -File .\publish_to_github.ps1 -RepoName "meu-dev-squad-kit"
#>
param(
    [string]$RepoName = "dev-squad-starter-kit",
    [string]$Description = "Starter Kit v3 da Dev Squad Multiagente para Windows, GitHub Actions, Copilot Pro e banco de contexto SQLite"
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host "`n=== Publicacao Automatica no GitHub (Repositorio Privado) ===" -ForegroundColor Cyan

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Error "Git nao encontrado. Instale com: winget install --id Git.Git -e"
    exit 1
}

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    Write-Host "GitHub CLI (gh) nao encontrado. Instalando via winget..." -ForegroundColor Yellow
    winget install --id GitHub.cli -e --accept-source-agreements --accept-package-agreements
    Write-Host "Reinicie o PowerShell e execute .\publish_to_github.ps1 novamente." -ForegroundColor Yellow
    exit 0
}

# Verifica autenticacao no GitHub
$null = gh auth status 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "Autenticacao no GitHub necessaria. Abrindo fluxo de login seguro..." -ForegroundColor Yellow
    gh auth login --web --git-protocol https
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Login no GitHub nao concluido."
        exit 1
    }
}

# Inicializa Git na branch main se ainda nao existir
if (-not (Test-Path ".git")) {
    git init -b main | Out-Null
}

git add .
$Status = git --no-pager status --porcelain
if ($Status) {
    git commit -m "chore: inicializa Dev Squad Starter Kit v3 com README, gate CI e Copilot Pro"
}

# Cria o repositorio privado e envia todos os arquivos
Write-Host "Criando repositorio privado '$RepoName' e enviando arquivos..." -ForegroundColor Cyan
gh repo create $RepoName --private --description $Description --source=. --remote=origin --push
if ($LASTEXITCODE -ne 0) {
    Write-Error "Falha ao criar ou enviar para o repositorio '$RepoName'. Verifique se ja existe um repo com esse nome."
    exit 1
}

$RepoUrl = (gh repo view --json url -q .url).Trim()
Write-Host "`n[CONCLUIDO] Repositorio privado publicado com sucesso:" -ForegroundColor Green
Write-Host "  $RepoUrl" -ForegroundColor White
Write-Host "`nProximo passo recomendado no GitHub:" -ForegroundColor Yellow
Write-Host "  Acesse Settings > Branches > Add branch protection rule para 'main' marcando:"
Write-Host "  - Require a pull request before merging"
Write-Host "  - Require status checks to pass before merging (acceptance-gate)`n"
