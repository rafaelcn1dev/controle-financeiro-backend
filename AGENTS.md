# AGENTS.md (controle-financeiro-backend)

Java 21, Spring Boot 4.x, Maven wrapper. Specs e regras: `../docs/requisitos.md`. Contrato: `../docs/api/openapi.json`.

## Ambiente (so no terminal atual, sem alterar o sistema)
- `. C:\dev\tools\use-java21.ps1`
- Banco: `podman compose up -d` (Podman, nao Docker)

## Comandos
- Build: `.\mvnw.cmd clean verify`
- Testes: `.\mvnw.cmd test` (integracao com Testcontainers; precisa do Podman ativo)
- Executar: `.\mvnw.cmd spring-boot:run`

## Regras
- Pacotes por feature; DTOs como records; entidades nunca expostas; erros em `ProblemDetail`.
- Tenant so vem do JWT. Segredos em variaveis de ambiente, `.env.example` versionado.
- Branch `feat/Txx-descricao`; commit `feat(escopo): mensagem (Txx)`.
