<#
.SYNOPSIS
    Script de aceite local (fail-fast) antes de subir qualquer alteracao para o GitHub.
    Bloqueia push direto na main, verifica segredos, roda testes/lint e checa README/CHANGELOG.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\acceptance_gate.ps1
#>
param(
    [switch]$AllowMain
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host "`n=== Acceptance Gate Local (Pre-Push GitHub) ===" -ForegroundColor Cyan

# 1. Protecao da branch main
if (Get-Command git -ErrorAction SilentlyContinue) {
    $Branch = (git --no-pager rev-parse --abbrev-ref HEAD 2>$null).Trim()
    if (-not $AllowMain -and ($Branch -eq "main" -or $Branch -eq "master")) {
        Write-Error "[BLOQUEADO] Voce esta na branch '$Branch'. Crie uma branch feat/ ou fix/ antes de subir alteracoes."
        exit 1
    }
    Write-Host "[OK] Branch atual segura: $Branch" -ForegroundColor Green

    # 2. Checagem de arquivos sensiveis staged
    $Staged = git --no-pager diff --cached --name-only
    foreach ($f in $Staged) {
        if ($f -match '(^|/)\.env$' -or $f -match '\.pem$|\.key$|id_rsa') {
            Write-Error "[BLOQUEADO] Arquivo sensivel detectado no staging: $f"
            exit 1
        }
    }
    Write-Host "[OK] Nenhum arquivo sensivel no staging." -ForegroundColor Green
}

# 3. Validacao de contrato API JSON
$ContractPath = "03-contratos\api_v1.json"
if (Test-Path $ContractPath) {
    try {
        $null = Get-Content $ContractPath -Raw -Encoding UTF8 | ConvertFrom-Json
        Write-Host "[OK] Contrato API valido: $ContractPath" -ForegroundColor Green
    } catch {
        Write-Error "[FALHA] JSON invalido em $ContractPath"
        exit 1
    }
}

# 4. Testes automatizados Python (fail-fast)
$PythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $PythonCmd) { $PythonCmd = Get-Command py -ErrorAction SilentlyContinue }
if ($PythonCmd -and (Test-Path "05-testes")) {
    $TestFiles = Get-ChildItem -Path "05-testes" -Filter "test_*.py" -Recurse -ErrorAction SilentlyContinue
    if ($TestFiles.Count -gt 0) {
        Write-Host "[TESTES] Executando testes unitarios em 05-testes..." -ForegroundColor Cyan
        & $PythonCmd.Source -m unittest discover -s "05-testes" -v
        if ($LASTEXITCODE -ne 0) {
            Write-Error "[FALHA] Testes unitarios falharam (exit $LASTEXITCODE). Push bloqueado."
            exit $LASTEXITCODE
        }
        Write-Host "[OK] Testes unitarios aprovados." -ForegroundColor Green
    }
}

# 5. Lint opcional com ruff se instalado
if (Get-Command ruff -ErrorAction SilentlyContinue) {
    if (Test-Path "04-src") {
        ruff check "04-src"
        if ($LASTEXITCODE -ne 0) {
            Write-Error "[FALHA] Lint ruff apontou erros em 04-src."
            exit $LASTEXITCODE
        }
        Write-Host "[OK] Lint ruff aprovado." -ForegroundColor Green
    }
}

# 6. Checagem documental obrigatoria
foreach ($doc in @("README.md", "CHANGELOG.md")) {
    if (-not (Test-Path $doc) -or ((Get-Item $doc).Length -lt 20)) {
        Write-Error "[FALHA] Documentacao obrigatoria ausente ou vazia: $doc"
        exit 1
    }
}
Write-Host "[OK] README.md e CHANGELOG.md presentes e preenchidos." -ForegroundColor Green

Write-Host "`n[APROVADO] Gate de aceite local concluido. Seguro para git push e abertura de PR.`n" -ForegroundColor Green
