---
inclusion: always
---

# Estado atual (29/12/2026)

## Backend

- `main` tem um commit: `chore: estrutura inicial do projeto (T01)`.
- A branch `feat/T01-projeto-spring-boot` tem, além dele, os commits `feat(projeto): projeto Spring Boot com pacotes por feature (T01)` e `chore(kiro): steering e spec inicial da E1 (T01)`. Não houve push.
- Pacote base `com.rafaelcn1dev.controlefinanceiro`, com os subpacotes `auth`, `compra`, `credor`, `grupo`, `lancamento`, `pessoa`, `receita` e `shared`. Cada um só tem `package-info.java`.
- Existem a classe `ControleFinanceiroBackendApplication` e o teste de contexto.
- Em `.kiro/specs/e1-fundacao/` há `requirements.md`, `design.md` e `tasks.md`, ainda vazios.

## Frontend

Sem projeto Angular, sem `src`, sem `package.json` e sem specs.

## Pendências de contexto

- `docs/api/openapi.json` não existe.
- As bases de conhecimento `cf-prompt-inicial` e `cf-levantamento-tarefas` não estavam acessíveis. Se o conteúdo for necessário, o usuário precisa passar o caminho dos arquivos ou colar o texto.

## Próximo passo sugerido

T02: Compose com PostgreSQL, usando Podman.
