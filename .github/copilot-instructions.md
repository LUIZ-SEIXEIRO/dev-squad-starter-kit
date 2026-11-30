# Instruções do Projeto para o GitHub Copilot

Você está revisando ou contribuindo em um projeto gerenciado pela **Dev Squad Multiagente** com proteção estrita da branch `main`.

## Regras Obrigatórias em Code Review e Edições

1. **Contract-First:** valide se qualquer mudança em endpoints ou payloads mantém total aderência ao arquivo `03-contratos/api_v1.json`. Sinalize divergências imediatamente.
2. **Escopo de Micro-Task:** prefira alterações cirúrgicas e modulares. Aponte refatorações fora de escopo que aumentem o risco de regressão.
3. **Qualidade e Casos de Borda:** verifique validação de entrada, tratamento de erros sem vazar stack traces, estados vazios/nulos, condições de corrida e compatibilidade com Windows (UTF-8 e `pathlib` / `Join-Path`).
4. **Segurança e LGPD:** bloqueie qualquer hardcoding de segredos, senhas, tokens, CPFs ou dados pessoais reais em código, testes ou logs.
5. **Documentação Viva:** confirme se alterações funcionais ou de setup foram refletidas em `README.md` e `CHANGELOG.md`.
