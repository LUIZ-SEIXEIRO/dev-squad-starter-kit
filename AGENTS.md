# AGENTS.md - Contexto Isolado do Projeto

- **Código do Projeto:** `{{PROJECT_CODE}}`
- **Nome:** {{PROJECT_NAME}}
- **Modo de Governança:** `{{PROJECT_MODE}}` *(Agnostico ou SP-Aguas)*
- **Banco de Contexto:** `project_context.db` (`python context_cli.py snapshot`)
- **Manifesto de Hardware e Instâncias:** `local_runtime.json` (`hw_probe.ps1`)
- **Contrato de API Vigente:** `03-contratos/api_v1.json`
- **Gate de Aceite GitHub:** `acceptance_gate.ps1` + `.github/workflows/acceptance-gate.yml`
- **Instruções Copilot Pro:** `.github/copilot-instructions.md`

## Regras Obrigatórias para Todos os Agentes

1. **Proteção Estrita da `main`:** nunca fazer push direto na `main`. Trabalhar sempre em `feat/`, `fix/` ou `release/` e rodar `acceptance_gate.ps1` antes do push.
2. **Revisão Conjunta com Copilot Pro:** todo PR aberto pelo `github-release-guardian` deve passar pelo GitHub Actions (`acceptance-gate.yml`) e pela revisão do GitHub Copilot antes da aprovação executiva de merge.
3. **Economia Máxima de Tokens:** rodar validações determinísticas localmente e consultar `python context_cli.py snapshot` antes de acionar a nuvem.
4. **Instâncias Rastreáveis no Windows:** registrar instalações em `local_runtime.json` via `manage_runtimes.ps1`, sem nunca remover ferramentas pré-existentes.
5. **Documentação Viva:** manter `README.md` e `CHANGELOG.md` sincronizados a cada entrega e fechamento de versão semântica (`vX.Y.Z`).
