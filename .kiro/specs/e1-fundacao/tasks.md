# Implementation Plan: E1 Fundação (backend)

## Overview

Cinco tarefas, uma por item do backlog (T01 a T05), executadas na ordem. Cada tarefa tem a própria branch `feat/Txx-descricao` e termina com um commit `feat(escopo): mensagem (Txx)`. Ao fim de cada tarefa, o agente mostra o resultado real dos comandos de verificação e para para aprovação. O commit só sai depois da aprovação.

Regras valem para todas as tarefas:

- Ambiente só na sessão do terminal: `. C:\dev\tools\use-java21.ps1`. Nada é alterado no sistema.
- Compose e Testcontainers usam Podman, não Docker.
- Sem push, `reset --hard`, rebase ou exclusão de arquivos sem pedir antes.
- Versões de dependências e actions só entram depois de confirmadas como existentes e estáveis.
- Linguagem de implementação: Java 21 (o design já usa Java e SQL).
- O design não tem seção Correctness Properties, então não há testes de propriedade. Os testes abaixo são exatamente os listados na estratégia de testes do design, sem acréscimos.

## Tasks

- [x] 1. T01: projeto Spring Boot (branch `feat/T01-projeto-spring-boot`, já existente)
  - [x] 1.1 Confirmar artefatos e ajustar `pom.xml`
    - Confirmar com `.\mvnw.cmd dependency:tree` a versão do Boot e os nomes dos artefatos que o parent gerencia.
    - Adicionar `springdoc-openapi-starter-webmvc-ui` `3.3.1` (única versão fixada à mão).
    - Se o springdoc 3.3.1 não funcionar com o Boot 4.2.1, parar e reportar a versão que resolve antes de seguir.
    - As dependências de JPA, Flyway, PostgreSQL e Testcontainers entram nas tarefas T03 e T05, para que `clean verify` continue passando sem banco enquanto não houver datasource.
    - _Requisitos: T01.1, T01.4_

  - [x] 1.2 Configurar o endpoint de saúde em `application.properties`
    - `management.endpoints.web.exposure.include=health`
    - `management.endpoint.health.show-details=never`
    - _Requisitos: T01.3_

  - [x] 1.3 Escrever teste de saúde
    - Em `src/test/java/.../`, teste de integração que chama `GET /actuator/health` e espera `UP`.
    - _Requisitos: T01.3_

  - [x] 1.4 Validar o build e revisar o `AGENTS.md`
    - Rodar `.\mvnw.cmd clean verify` com o JDK 21 da sessão e mostrar o resultado real.
    - Conferir que os comandos do `AGENTS.md` continuam corretos e corrigir apenas se algum mudou.
    - Parar para aprovação. Depois, commit `feat(projeto): ... (T01)`.
    - _Requisitos: T01.2, T01.5_

- [ ] 2. T02: Compose com PostgreSQL (branch `feat/T02-compose-postgres`)
  - [ ] 2.1 Criar `.env.example` e ajustar `.gitignore` e `.gitattributes`
    - `.env.example` com `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_OWNER_USER`, `DB_OWNER_PASSWORD`, `DB_APP_USER`, `DB_APP_PASSWORD`, conforme o design.
    - Garantir `.env` no `.gitignore`.
    - Adicionar `*.sh text eol=lf` ao `.gitattributes`.
    - _Requisitos: T02.2_

  - [ ] 2.2 Criar `compose/initdb/01-app-role.sh`
    - Script que cria o papel da aplicação com `LOGIN`, `NOSUPERUSER`, `NOCREATEDB`, `NOCREATEROLE` e `NOBYPASSRLS`, usando `DB_APP_USER` e `DB_APP_PASSWORD`.
    - _Requisitos: T02.4_

  - [ ] 2.3 Criar `compose.yaml`
    - Serviço `postgres` com imagem oficial em tag de versão maior estável (confirmar a tag no Docker Hub; sem `latest`).
    - Variáveis do dono e do papel da aplicação vindas do `.env`, porta `${DB_PORT}:5432`, volume nomeado `pgdata`, `./compose/initdb` montado somente leitura em `/docker-entrypoint-initdb.d`, e `healthcheck` com `pg_isready`.
    - _Requisitos: T02.1, T02.2, T02.4, T02.5_

  - [ ] 2.4 Validar o Compose e apresentar para aprovação
    - Criar o `.env` local a partir do exemplo, rodar `podman compose up -d`, confirmar saúde e o papel da aplicação.
    - Rodar `podman compose down`, subir de novo e confirmar que os dados persistem.
    - Mostrar os resultados reais. Parar para aprovação. Depois, commit `feat(compose): ... (T02)`.
    - _Requisitos: T02.1, T02.5_

- [ ] 3. T03: Flyway e migrations iniciais (branch `feat/T03-flyway-migrations`)
  - [ ] 3.1 Adicionar dependências e configuração do banco
    - Dependências: `spring-boot-starter-data-jpa`, o starter do Flyway do Boot 4, `flyway-database-postgresql` e `postgresql` (runtime). Confirmar os nomes com `dependency:tree`.
    - `application.properties` conforme o design: `spring.config.import` do `.env`, datasource com o papel da aplicação, Flyway com o dono e placeholder `app_user`, `ddl-auto=validate`, `open-in-view=false`. Sem valor padrão para usuário e senha.
    - _Requisitos: T02.3, T03.1, T03.6_

  - [ ] 3.2 Criar `V1__tenant_e_usuario.sql`
    - Em `src/main/resources/db/migration/`: grants e `ALTER DEFAULT PRIVILEGES` para o papel da aplicação, tabelas `tenant` e `usuario`, constraints `ck_usuario_perfil` e `ck_usuario_tenant_obrigatorio`, índices `uq_usuario_email` (`lower(email)`) e `ix_usuario_tenant`.
    - _Requisitos: T03.2, T03.3, T03.4_

  - [ ] 3.3 Validar a partida com o banco do Compose
    - Com `podman compose up -d` ativo, rodar `.\mvnw.cmd spring-boot:run` duas vezes seguidas. Confirmar migration aplicada na primeira, nada aplicado na segunda e Hibernate sem erro.
    - Até o T05, os testes de contexto rodam contra o banco do Compose pelo `.env`. O T05 troca isso pelo Testcontainers.
    - Mostrar os resultados reais. Parar para aprovação. Depois, commit `feat(banco): ... (T03)`.
    - _Requisitos: T03.1, T03.5, T03.6_

- [ ] 4. T04: erros, validação e OpenAPI (branch `feat/T04-erros-openapi`)
  - [ ] 4.1 Criar o tratamento de erros em `shared/web`
    - `RecursoNaoEncontradoException`, `record CampoInvalido(String campo, String mensagem)` e `GlobalExceptionHandler` (`@RestControllerAdvice` estendendo `ResponseEntityExceptionHandler`).
    - Overrides de `MethodArgumentNotValidException` e `HandlerMethodValidationException` (400 com `erros[]`), handlers de `ConstraintViolationException` (400), `RecursoNaoEncontradoException` (404) e `Exception` (500 com detalhe fixo, causa só no log).
    - _Requisitos: T04.1, T04.2, T04.3_

  - [ ] 4.2 Configurar erros fora do MVC e springdoc
    - `server.error.include-stacktrace=never` e `server.error.include-message=never`.
    - Confirmar que `/v3/api-docs` e `/swagger-ui.html` respondem com o springdoc escolhido no 1.1.
    - _Requisitos: T04.3, T04.4_

  - [ ] 4.3 Escrever `TratamentoErrosTest` (`@WebMvcTest` com controller de teste)
    - Corpo inválido retorna 400 com `erros[]`, status, título e detalhe.
    - Rota inexistente retorna 404 em `ProblemDetail`.
    - `RuntimeException("segredo")` retorna 500 sem a palavra "segredo" e sem stack trace.
    - _Requisitos: T04.1, T04.2, T04.3, T04.6_

  - [ ] 4.4 Documentar o procedimento de exportação no `README.md`
    - Registrar o comando `.\mvnw.cmd test -Dtest=OpenApiExportTest -Dopenapi.export=true`. O teste em si e o teste de `/v3/api-docs` dependem do `PostgresTestSupport` e ficam na tarefa 5.4.
    - Rodar `.\mvnw.cmd test` e mostrar o resultado real. Parar para aprovação. Depois, commit `feat(api): ... (T04)`.
    - _Requisitos: T04.5_

- [ ] 5. T05: Testcontainers e CI (branch `feat/T05-testcontainers-ci`)
  - [ ] 5.1 Teste de fumaça do Testcontainers sobre Podman (primeiro passo)
    - Adicionar `testcontainers-postgresql`, `testcontainers-junit-jupiter`, `spring-boot-testcontainers` e `spring-boot-starter-data-jpa-test` (escopo test), confirmando os nomes com `dependency:tree`.
    - Criar teste que sobe um `PostgreSQLContainer` e executa `SELECT 1`.
    - Se falhar no Windows com Podman, parar e reportar o problema e a configuração tentada (`DOCKER_HOST`, `TESTCONTAINERS_RYUK_DISABLED`, `TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE`) antes de continuar. As variáveis valem só para o terminal da sessão.
    - _Requisitos: T05.1_

  - [ ] 5.2 Criar `PostgresTestSupport` e migrar os testes existentes
    - Em `src/test/java/.../suporte/`: container singleton por JVM, papel da aplicação criado pelo dono com senha de teste fixa, `@DynamicPropertySource` com datasource do papel da aplicação e Flyway do dono, mais o placeholder `app_user`. Sem `@ServiceConnection`.
    - Fazer `ControleFinanceiroBackendApplicationTests` e o teste de saúde usarem o suporte, sem depender do banco do Compose.
    - _Requisitos: T05.1, T05.3_

  - [ ] 5.3 Escrever `MigracaoV1Test`
    - E-mail duplicado, inclusive com caixa diferente, é rejeitado.
    - Perfil fora da lista é rejeitado.
    - `tenant_id` nulo é rejeitado para `ADMIN` e `USUARIO` e aceito para `PLATFORM_ADMIN`.
    - Segunda execução de `Flyway.migrate()` aplica 0 migrations e o schema não muda.
    - Como papel da aplicação, `INSERT` e `SELECT` funcionam e `CREATE TABLE` e `DROP TABLE` falham.
    - Cada caso começa com tabelas limpas (`@BeforeEach`) ou usa rollback.
    - _Requisitos: T05.2, T05.3, T03.3, T03.4, T03.5, T02.4_

  - [ ] 5.4 Escrever os testes de OpenAPI (pendentes do T04)
    - Teste de integração: `GET /v3/api-docs` retorna 200 e `GET /swagger-ui.html` redireciona para a interface.
    - `OpenApiExportTest`: busca `/v3/api-docs` com `MockMvc`, formata o JSON com indentação e ordem estável e grava em `../docs/api/openapi.json`, só com `-Dopenapi.export=true` (`Assumptions.assumeTrue` caso contrário).
    - _Requisitos: T04.4, T04.5_

  - [ ] 5.5 Criar `.github/workflows/ci.yml`
    - Disparo em `push` e `pull_request`, `permissions: contents: read`, `checkout`, `setup-java` (Temurin 21, cache Maven) e `./mvnw -B verify`. Versões maiores das actions confirmadas antes de usar. Sem segredos.
    - Garantir `mvnw` executável no Git (`git update-index --chmod=+x mvnw`) e `*.cmd` com CRLF no `.gitattributes`, se ainda não estiver.
    - _Requisitos: T05.4, T05.5_

  - [ ] 5.6 Validar e apresentar para aprovação
    - Rodar `.\mvnw.cmd clean verify` sobre o Podman e mostrar o resultado real.
    - Parar para aprovação. Depois, commit `feat(testes): ... (T05)`. A primeira execução do workflow no GitHub depende de push, que só ocorre se o usuário pedir.
    - _Requisitos: T05.1, T05.2, T05.3_

## Notes

- Os testes listados são os do design. Não foram marcados como opcionais porque a convenção do projeto manda incluir testes apenas onde o design e o backlog os exigem, e todos eles estão nessa lista.
- O T01 já tem commits na branch `feat/T01-projeto-spring-boot`. As alterações novas entram nela.
- Ordem das dependências: o Flyway e o JPA entram no T03 e o Testcontainers no T05, para manter o `clean verify` verde em cada tarefa.
- Os testes que precisam do `PostgresTestSupport` (T04.4 e T04.5) ficam na tarefa 5.4, por dependerem do container criado no T05.
- Ao fim de cada tarefa, apresentar o resultado real e esperar aprovação antes do commit e antes de iniciar a tarefa seguinte.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2", "2.1"] },
    { "id": 2, "tasks": ["1.3", "2.2"] },
    { "id": 3, "tasks": ["1.4", "2.3"] },
    { "id": 4, "tasks": ["2.4"] },
    { "id": 5, "tasks": ["3.1"] },
    { "id": 6, "tasks": ["3.2"] },
    { "id": 7, "tasks": ["3.3"] },
    { "id": 8, "tasks": ["4.1"] },
    { "id": 9, "tasks": ["4.2"] },
    { "id": 10, "tasks": ["4.3"] },
    { "id": 11, "tasks": ["4.4"] },
    { "id": 12, "tasks": ["5.1"] },
    { "id": 13, "tasks": ["5.2"] },
    { "id": 14, "tasks": ["5.3", "5.4"] },
    { "id": 15, "tasks": ["5.5"] },
    { "id": 16, "tasks": ["5.6"] }
  ]
}
```
