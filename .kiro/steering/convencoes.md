---
inclusion: always
---

# Convenções de trabalho

## Ambiente

Nunca alterar o sistema. Configurar só a sessão do terminal:

- Java: `. C:\dev\tools\use-java21.ps1`
- Node: `. C:\dev\tools\use-node22.ps1` (Node 22.22.1, sem `nvm use`)
- Banco: `podman compose up -d`. O projeto usa Podman, não Docker.

## Comandos do backend

- Build: `.\mvnw.cmd clean verify`
- Testes: `.\mvnw.cmd test` (integração com Testcontainers, precisa do Podman ativo)
- Executar: `.\mvnw.cmd spring-boot:run`

## Comandos do frontend

`npm ci`, `npm start`, `npm test`, `npm run build`.

## Código

- Pacotes por feature.
- DTOs como records. Entidades nunca são expostas.
- Erros em `ProblemDetail`.
- Valores monetários em `BigDecimal` e `numeric(12,2)`.
- Segredos em variáveis de ambiente, com `.env.example` versionado.
- No frontend: standalone components, signals, reactive forms, rotas lazy, TypeScript strict e sem APIs depreciadas.

## Git

- Branch `feat/Txx-descricao`.
- Commit `feat(escopo): mensagem (Txx)`.
- Sem push, `reset --hard`, rebase ou exclusão de arquivos sem pedir.

## Fluxo

Uma tarefa por vez, parando para aprovação ao terminar cada uma. Não adicionar testes fora do pedido, exceto onde o backlog manda usar TDD (T16 e T28) ou exige teste (T05, T11).
