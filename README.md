# Dev Squad Starter Kit v3 (Windows + GitHub + Copilot Pro)

Kit completo para desenvolver projetos localmente no Windows com **versionamento contínuo no GitHub**, **proteção da branch `main`**, **gate de aceite local e via GitHub Actions**, **integração nativa com GitHub Copilot Pro**, **varredura de hardware**, **instalação e desinstalação rastreada de instâncias** e **banco de contexto SQLite**.

## Arquitetura da Equipe Multiagente

- **Orquestração, Contexto e Aprovação:** `dev-squad-orchestrator`, `context-task-shaper`, `context-db-manager`, `executive-approval-concierge`
- **Versionamento e Ponte GitHub/Copilot:** `github-release-guardian`
- **Produto, Design e Arquitetura:** `product-discovery-po`, `ux-ui-designer`, `dev-architect`
- **Engenharia:** `frontend-dev`, `backend-dev`
- **Qualidade e Caça a Bugs:** `qa-test-engineer`, `bug-hunter-qa`
- **Operação Windows, Release e Documentação:** `windows-deploy-runner`, `uat-release-manager`, `tech-writer`

## Arquivos do Starter Kit v3

- `publish_to_github.ps1`: cria o repositório **privado** na sua conta GitHub e envia todos os arquivos em 1 comando via `gh`.
- `init_project.ps1`: cria a pasta isolada de um novo projeto, roda `hw_probe.ps1`, inicializa `project_context.db` e o Git na branch `main`.
- `hw_probe.ps1`: analisa CPU, RAM, GPU/VRAM, discos disponíveis e endpoint remoto opcional, recomendando o perfil ideal (`leve`, `hibrido_leve` ou `acelerado`) em `local_runtime.json`.
- `manage_runtimes.ps1`: instala ou desinstala runtimes (`python`, `node`, `git`, `gh`, `ollama`, `rg`) via `winget` e modelos Ollama em unidade com folga, marcando o que foi instalado pelo projeto (`installed_by_project: true`) para nunca remover ferramentas pré-existentes. Suporta `-DryRun`.
- `acceptance_gate.ps1`: trava fail-fast local antes do `git push` (bloqueia push direto na `main`, checa segredos, roda testes/lint e valida `README.md` e `CHANGELOG.md`).
- `.github/workflows/acceptance-gate.yml`: gate nativo no GitHub Actions para validar todo Pull Request destinado à `main`.
- `.github/copilot-instructions.md`: regras da squad lidas automaticamente pelo GitHub Copilot Pro em Code Reviews de PR e no Agent Mode do VS Code.
- `teardown_project.ps1`: limpa `.venv`, caches, modelos exclusivos e (com `-RemoveProjectRuntimes`) desinstala apenas instâncias criadas pelo projeto.
- `export_portable.ps1`: empacota o projeto leve em `.zip` para levar para outro equipamento Windows.
- `context_cli.py`, `schema.sql` e `project_context.db`: banco SQLite de contexto com snapshot compacto e scorecard de qualidade.

## Instruções de Uso no Windows

### 1. Publicar este kit como repositório privado no seu GitHub
Extraia o `.zip`, abra o PowerShell dentro da pasta extraída e execute:

```powershell
powershell -ExecutionPolicy Bypass -File .\publish_to_github.ps1
```

### 2. Inicializar um novo projeto isolado
```powershell
powershell -ExecutionPolicy Bypass -File .\init_project.ps1 -ProjectCode "APP-01" -ProjectName "Meu Piloto" -Mode "Agnostico"
```
*(Para projetos institucionais da SP-Águas, use `-Mode "SP-Aguas"`.)*

### 3. Verificar ou instalar instâncias necessárias (com simulação segura)
```powershell
powershell -ExecutionPolicy Bypass -File .\manage_runtimes.ps1 -Action status
powershell -ExecutionPolicy Bypass -File .\manage_runtimes.ps1 -Action install -Tools git,gh,python -DryRun
```

### 4. Economizar tokens com snapshot de contexto e scorecard
```powershell
python context_cli.py add-demand --project "APP-01" --title "MVP Inicial" --track new_product
python context_cli.py snapshot
python context_cli.py scorecard
```
Cole a saída compacta do `snapshot` no chat ao acionar `/dev-squad-orchestrator` ou `/context-task-shaper`.

### 5. Fluxo protegido no GitHub com Copilot Pro
```powershell
git checkout -b feat/01-estrutura-inicial
powershell -ExecutionPolicy Bypass -File .\acceptance_gate.ps1
git push -u origin feat/01-estrutura-inicial
gh pr create --fill
```
No GitHub, ative a proteção da branch `main` (*Settings > Branches*) exigindo Pull Request e o check `acceptance-gate` verde antes do merge.

### 6. Portabilidade entre máquinas ou encerramento limpo
```powershell
powershell -ExecutionPolicy Bypass -File .\export_portable.ps1
powershell -ExecutionPolicy Bypass -File .\teardown_project.ps1 -DryRun
```
