# E1 Fundação (backend): design

Este documento detalha como cumprir `requirements.md` (T01 a T05). Domínio e backlog estão em `../../../../docs/requisitos.md`.

## Overview

O E1 entrega a base técnica: projeto Spring Boot que sobe, PostgreSQL local via Podman, schema versionado com Flyway, tratamento padronizado de erros, documentação OpenAPI exportável e testes de integração contra PostgreSQL real, com CI.

Decisões de design e motivos:

| Decisão | Motivo |
|---|---|
| Dois usuários de banco: dono (`DB_OWNER_*`) roda o Flyway, aplicação (`DB_APP_*`) só tem DML | O dono de uma tabela ignora RLS. Com a aplicação fora da posse, o T09 funciona sem mudar a conexão. |
| Ids `uuid` com `gen_random_uuid()` (nativo desde o PostgreSQL 13) | Evita sequences e permissões extras para o usuário da aplicação. `docs/requisitos.md` não fixa o tipo, então esta é uma escolha minha para você validar. |
| `perfil` como `varchar` com `CHECK` | Mais simples de evoluir por migration do que um enum nativo do PostgreSQL. |
| E-mail único por índice em `lower(email)` | O requisito diz "único no sistema inteiro". Sem normalizar, `A@x.com` e `a@x.com` seriam contas diferentes. |
| Exportação do OpenAPI por um teste, não por plugin Maven | O plugin sobe a aplicação na fase `integration-test` e exigiria um banco fora do controle do Testcontainers. O teste reaproveita o container. |
| Todos os testes no Surefire, nomeados `*Test` | Mantém o `AGENTS.md` correto: `.\mvnw.cmd test` já roda a integração. |
| Sem entidades JPA no E1 | `tenant` e `usuario` ganham entidade no E2. Até lá, `ddl-auto=validate` está configurado mas não tem o que validar. |

## Architecture

```mermaid
flowchart LR
    subgraph Local
        ENV[".env (não versionado)"] --> APP[Spring Boot]
        ENV --> COMPOSE[podman compose]
        COMPOSE --> PG[(PostgreSQL)]
        INIT["initdb/01-app-role.sh"] --> PG
    end
    APP -- "Flyway: DB_OWNER_*" --> PG
    APP -- "Pool Hikari: DB_APP_*" --> PG
    subgraph Testes
        TC[Testcontainers] --> PGT[(PostgreSQL efêmero)]
        TC --> ROLE[cria papel da aplicação]
    end
    subgraph CI
        GHA[GitHub Actions] --> MVN["./mvnw verify"]
        MVN --> TC
    end
```

Fluxo de partida: o Flyway conecta como dono, aplica as migrations e concede DML ao usuário da aplicação. Depois o Hibernate valida o schema e o pool abre conexões como usuário da aplicação.

### Estrutura de arquivos

```
controle-financeiro-backend/
  compose.yaml
  .env.example                       (versionado)
  .env                               (ignorado pelo Git)
  compose/initdb/01-app-role.sh      cria o papel da aplicação
  .github/workflows/ci.yml
  src/main/java/com/rafaelcn1dev/controlefinanceiro/
    shared/web/GlobalExceptionHandler.java
    shared/web/RecursoNaoEncontradoException.java
    (auth, credor, pessoa, grupo, receita, compra, lancamento: já existem com package-info)
  src/main/resources/
    application.properties
    db/migration/V1__tenant_e_usuario.sql
  src/test/java/.../
    suporte/PostgresTestSupport.java
    banco/MigracaoV1Test.java
    shared/web/TratamentoErrosTest.java
    ControleFinanceiroBackendApplicationTests.java   (já existe)
    openapi/OpenApiExportTest.java
```

## Components and Interfaces

### T01 Projeto

O skeleton já existe (Java 21, Boot 4.2.1, pacotes por feature, Actuator, Validation, WebMVC). O que falta:

- O endpoint de saúde é `GET /actuator/health`, já fornecido pelo Actuator. Exposição limitada a `health` (`management.endpoints.web.exposure.include=health`). O detalhe do componente não é exposto (`management.endpoint.health.show-details=never`).
- `.\mvnw.cmd clean verify` precisa passar com o JDK 21 da sessão. Isso é verificado rodando o comando, não só lendo o `pom.xml`.
- O `AGENTS.md` já lista os comandos corretos. Será revisado ao final do E1 se algum comando mudar.
- Nenhuma versão é fixada à mão quando o `spring-boot-starter-parent` já gerencia a dependência (Flyway, driver PostgreSQL, Testcontainers). A única exceção é o springdoc, que o parent não gerencia.

#### Dependências a adicionar no `pom.xml`

| Dependência | Escopo | Versão |
|---|---|---|
| `spring-boot-starter-data-jpa` | compile | gerenciada pelo parent |
| `spring-boot-starter-flyway` e `org.flywaydb:flyway-database-postgresql` | compile | gerenciada pelo parent |
| `org.postgresql:postgresql` | runtime | gerenciada pelo parent |
| `org.springdoc:springdoc-openapi-starter-webmvc-ui` | compile | `3.3.1`, confirmada como release atual no [Maven Central](https://repo1.maven.org/maven2/org/springdoc/springdoc-openapi-starter-webmvc-ui/maven-metadata.xml). A linha 3.x é a destinada ao Spring Boot 4 ([BellSoft](https://bell-sw.com/blog/documenting-rest-api-with-swagger-in-spring-boot-3/)). |
| `spring-boot-starter-data-jpa-test`, `spring-boot-testcontainers` | test | gerenciada pelo parent |
| `org.testcontainers:testcontainers-postgresql`, `org.testcontainers:testcontainers-junit-jupiter` | test | gerenciada pelo BOM do Boot |

Dois pontos a confirmar na implementação, antes de escrever código sobre eles:

1. Os nomes dos artefatos do Testcontainers (a linha 2.x renomeou módulos) e do starter do Flyway no Boot 4. Conferir com `.\mvnw.cmd dependency:tree`.
2. A compatibilidade do springdoc 3.3.1 com o Boot 4.2.1, verificada subindo a aplicação e abrindo `/v3/api-docs`. Se falhar, reportar a versão que resolve antes de seguir.

### T02 Compose e PostgreSQL

`compose.yaml` com um serviço `postgres`:

- Imagem oficial `postgres`, com tag de versão maior estável (confirmar a tag no Docker Hub na implementação; não usar `latest`).
- `POSTGRES_USER=${DB_OWNER_USER}`, `POSTGRES_PASSWORD=${DB_OWNER_PASSWORD}`, `POSTGRES_DB=${DB_NAME}`. O dono do banco é o usuário criado pela imagem.
- Variáveis `DB_APP_USER` e `DB_APP_PASSWORD` repassadas ao container para o script de init.
- Porta `${DB_PORT}:5432` e volume nomeado `pgdata` em `/var/lib/postgresql` (na imagem 18+ o PGDATA é `/var/lib/postgresql/18/docker`; montar em `/data` deixaria os dados em volume anônimo).
- `./compose/initdb` montado em `/docker-entrypoint-initdb.d` (somente leitura).
- `healthcheck` com `pg_isready`.

`compose/initdb/01-app-role.sh` cria o papel da aplicação:

```bash
#!/bin/sh
set -e
psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" <<SQL
CREATE ROLE "$DB_APP_USER" LOGIN PASSWORD '$DB_APP_PASSWORD'
  NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
SQL
```

Notas:

- Scripts em `docker-entrypoint-initdb.d` rodam só na primeira inicialização do volume. Para recriar o papel é preciso `podman compose down -v`, que apaga os dados. O `down` comum preserva o volume (T02.5).
- O arquivo `.sh` precisa de fim de linha LF. Adicionar `*.sh text eol=lf` ao `.gitattributes`.
- Os grants de tabela ficam na migration (abaixo), porque dependem das tabelas existirem.
- `.env.example` versionado, `.env` no `.gitignore`:

```
DB_HOST=localhost
DB_PORT=5432
DB_NAME=controle_financeiro
DB_OWNER_USER=cf_owner
DB_OWNER_PASSWORD=trocar-no-env-local
DB_APP_USER=cf_app
DB_APP_PASSWORD=trocar-no-env-local
```

### T03 Flyway

Configuração em `application.properties`, tudo vindo de variáveis de ambiente:

```properties
spring.config.import=optional:file:.env[.properties]

spring.datasource.url=jdbc:postgresql://${DB_HOST:localhost}:${DB_PORT:5432}/${DB_NAME}
spring.datasource.username=${DB_APP_USER}
spring.datasource.password=${DB_APP_PASSWORD}

spring.flyway.user=${DB_OWNER_USER}
spring.flyway.password=${DB_OWNER_PASSWORD}
spring.flyway.placeholders.app_user=${DB_APP_USER}

spring.jpa.hibernate.ddl-auto=validate
spring.jpa.open-in-view=false
```

O `spring.config.import` lê o `.env` da raiz do projeto como arquivo de propriedades, então `.\mvnw.cmd spring-boot:run` funciona sem exportar variáveis. Variáveis reais do ambiente têm precedência sobre o arquivo, o que serve ao CI e ao deploy. Se `spring.flyway.url` não for informada, o Flyway usa a URL do datasource com o usuário dono. Sem valor padrão para senhas: se faltar variável, a aplicação não sobe.

#### Migration `V1__tenant_e_usuario.sql`

```sql
-- Papel da aplicação só recebe DML. Definido antes das tabelas para valer para elas.
GRANT USAGE ON SCHEMA public TO "${app_user}";
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO "${app_user}";

CREATE TABLE tenant (
    id    uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    nome  varchar(150) NOT NULL,
    ativo boolean      NOT NULL DEFAULT true
);

CREATE TABLE usuario (
    id         uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id  uuid         REFERENCES tenant (id),
    email      varchar(254) NOT NULL,
    senha_hash varchar(100) NOT NULL,
    perfil     varchar(20)  NOT NULL,
    ativo      boolean      NOT NULL DEFAULT true,
    CONSTRAINT ck_usuario_perfil
        CHECK (perfil IN ('PLATFORM_ADMIN', 'ADMIN', 'USUARIO')),
    CONSTRAINT ck_usuario_tenant_obrigatorio
        CHECK (perfil = 'PLATFORM_ADMIN' OR tenant_id IS NOT NULL)
);

CREATE UNIQUE INDEX uq_usuario_email ON usuario (lower(email));
CREATE INDEX ix_usuario_tenant ON usuario (tenant_id);
```

`ALTER DEFAULT PRIVILEGES` sem `FOR ROLE` vale para objetos criados pelo usuário que executa a migration, que é o dono. O papel da aplicação não recebe `CREATE`, `DROP` nem `TRUNCATE`. `flyway_schema_history` pertence ao dono e fica invisível para a aplicação.

Convenção para os próximos épicos: nome `V{n}__descricao.sql`, nunca editar migration já aplicada, e toda tabela com `tenant_id` nasce na migration do seu épico.

Idempotência (T03.5): o Flyway registra as versões aplicadas. A segunda partida encontra o schema atual e não executa nada.

### T04 Erros, validação e OpenAPI

#### `GlobalExceptionHandler`

`@RestControllerAdvice` em `shared/web`, estendendo `ResponseEntityExceptionHandler`. Essa base já converte as exceções do Spring MVC em `ProblemDetail`, inclusive `NoResourceFoundException` (rota inexistente, 404) e `HttpMessageNotReadableException` (400). O handler acrescenta:

| Exceção | Status | Conteúdo |
|---|---|---|
| `MethodArgumentNotValidException` (override) | 400 | `title` "Dados inválidos", `detail` resumido e propriedade `erros`: lista de `{campo, mensagem}` |
| `HandlerMethodValidationException` (override) | 400 | mesmo formato, para validação de parâmetros de método |
| `ConstraintViolationException` | 400 | mesmo formato, caminho da propriedade como `campo` |
| `RecursoNaoEncontradoException` | 404 | `title` "Recurso não encontrado". Será usada a partir do E2 para o RN09. |
| `Exception` (genérica) | 500 | `title` "Erro interno", `detail` fixo "Ocorreu um erro inesperado." A causa vai para o log, nunca para a resposta. |

Exemplo de resposta de validação:

```json
{
  "type": "about:blank",
  "title": "Dados inválidos",
  "status": 400,
  "detail": "Um ou mais campos são inválidos.",
  "instance": "/exemplo",
  "erros": [
    { "campo": "nome", "mensagem": "não deve estar em branco" }
  ]
}
```

O DTO de cada item é um `record CampoInvalido(String campo, String mensagem)`. `spring.mvc.problemdetails.enabled` não é necessário, porque o handler cobre os casos explicitamente. O 500 não inclui `stackTrace`, nome de classe nem mensagem da exceção. `server.error.include-stacktrace=never` e `server.error.include-message=never` cobrem erros fora do MVC.

Observação para o E2: quando o Spring Security entrar, 401 e 403 também precisam sair como `ProblemDetail`. Isso fica fora do E1.

#### springdoc

- Interface em `/swagger-ui.html`, documento em `/v3/api-docs`.
- Em produção essas rotas podem ser desligadas com `springdoc.api-docs.enabled=false` (decisão do E6).

#### Exportação para `docs/api/openapi.json`

`OpenApiExportTest` carrega o contexto contra o PostgreSQL do Testcontainers, faz `GET /v3/api-docs` com `MockMvc`, formata o JSON com indentação e ordem estável e grava em `../docs/api/openapi.json`. O teste só grava quando recebe `-Dopenapi.export=true`; sem a propriedade, usa `Assumptions.assumeTrue` e fica ignorado, para não alterar arquivos fora do repositório em um `verify` normal.

Procedimento documentado no `README.md`:

```
.\mvnw.cmd test -Dtest=OpenApiExportTest -Dopenapi.export=true
```

O arquivo nunca é editado à mão. Como o repositório da raiz é outro, o commit do `openapi.json` é feito lá.

### T05 Testcontainers e CI

#### Suporte de teste

`PostgresTestSupport` em `src/test/java/.../suporte`: padrão de container singleton, iniciado uma vez por JVM.

1. Sobe `PostgreSQLContainer` com o usuário dono como usuário do container.
2. Pelo usuário dono, cria o papel da aplicação com senha de teste fixa (credenciais descartáveis, sem valor fora do container).
3. Registra via `@DynamicPropertySource`: `spring.datasource.*` com o papel da aplicação e `spring.flyway.*` com o dono, mais o placeholder `app_user`.

Não se usa `@ServiceConnection` porque ele ligaria o datasource ao dono, o que esconderia erros de permissão. Com o papel real da aplicação, um teste que tente DDL falha como falharia em produção.

Cada classe de teste que precisa do banco herda ou importa o suporte. O container é novo a cada execução de Maven, então não há dependência de dados anteriores nem do banco do Compose (T05.3). Testes que precisam de estado limpo (constraints) rodam cada caso em transação com rollback ou limpam as tabelas no `@BeforeEach`.

#### Podman

O Testcontainers fala com a API compatível com Docker. Com Podman no Windows, o esperado é:

- `podman machine` ativa e o socket exposto, com `DOCKER_HOST` apontando para o pipe do Podman no terminal da sessão.
- Possível necessidade de `TESTCONTAINERS_RYUK_DISABLED=true` ou de `TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE`, dependendo de como o socket é montado no container Ryuk.

Isso depende do ambiente e não está confirmado. Conforme os requisitos, a primeira ação do T05 é um teste mínimo (subir um `PostgreSQLContainer` e fazer `SELECT 1`). Se falhar, o problema e a configuração tentada são reportados antes de continuar. As variáveis necessárias entram no `README.md`, nunca no sistema.

#### GitHub Actions

`.github/workflows/ci.yml`:

```yaml
name: CI
on:
  push:
  pull_request:
permissions:
  contents: read
jobs:
  verify:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@<major estável>
      - uses: actions/setup-java@<major estável>
        with:
          distribution: temurin
          java-version: '21'
          cache: maven
      - run: ./mvnw -B verify
```

- As versões maiores das actions são confirmadas na implementação, em vez de copiadas daqui.
- O runner `ubuntu-latest` já traz Docker, então o Testcontainers funciona sem configuração. O Podman vale só para a máquina local.
- Não há segredos. Os testes usam credenciais descartáveis geradas no código. Qualquer credencial futura vem de `vars.*` do repositório.
- O `mvnw` precisa de permissão de execução no Git (`git update-index --chmod=+x mvnw`) e `*.cmd` com CRLF no `.gitattributes`, se ainda não estiver assim.

## Data Models

```mermaid
erDiagram
    TENANT ||--o{ USUARIO : "tem"
    TENANT {
        uuid id PK
        varchar nome
        boolean ativo
    }
    USUARIO {
        uuid id PK
        uuid tenant_id FK "nulo só para PLATFORM_ADMIN"
        varchar email "único por lower(email)"
        varchar senha_hash
        varchar perfil "PLATFORM_ADMIN, ADMIN, USUARIO"
        boolean ativo
    }
```

Restrições no banco:

| Restrição | Garante | Requisito |
|---|---|---|
| `ck_usuario_perfil` | perfil só aceita os três valores | T03.4 |
| `ck_usuario_tenant_obrigatorio` | `tenant_id` nulo apenas para `PLATFORM_ADMIN` | T03.3 |
| `uq_usuario_email` em `lower(email)` | e-mail único no sistema inteiro | T03.3 |
| FK `usuario.tenant_id` | usuário aponta para tenant existente | T03.2 |

O E1 não cria `@TenantId`, filtros nem RLS. As tabelas `tenant` e `usuario` são cobertas no T09, quando o RLS for habilitado.

## Error Handling

| Situação | Comportamento |
|---|---|
| Variável de banco ausente | A aplicação falha na partida com erro de resolução de placeholder. Não há valor padrão para usuário e senha. |
| Papel da aplicação inexistente (volume antigo sem o script de init) | O `GRANT` da migration falha e o Flyway aborta a partida. A mensagem do README orienta recriar o volume. |
| Migration com erro | O Flyway aborta a partida. Não há `baseline` nem `repair` automático. |
| Schema diferente do mapeamento | O Hibernate (`validate`) aborta a partida. Passa a valer quando houver entidades. |
| Erro de validação, rota inexistente, exceção inesperada | `ProblemDetail`, conforme a tabela do T04, sem dados internos. |
| Podman indisponível nos testes | O teste de fumaça do T05 falha cedo, com mensagem de causa clara. |

## Testing Strategy

Property-based testing não se aplica ao E1. O épico é infraestrutura, configuração, migrations e tratamento de erros do framework. Não há função pura com um espaço de entradas amplo, e rodar 100 iterações não acharia mais defeitos que 2 ou 3 exemplos. Por isso este design não tem seção Correctness Properties nem usa o tool de prework. A estratégia é de testes de exemplo e de integração.

| Teste | Tipo | Cobre |
|---|---|---|
| Fumaça do Testcontainers: sobe PostgreSQL e executa `SELECT 1` | integração | T05.1, validação do Podman |
| `ControleFinanceiroBackendApplicationTests` (contexto sobe com Flyway aplicado e Hibernate `validate`) | integração | T01.3, T03.1, T03.6 |
| `GET /actuator/health` retorna `UP` com `MockMvc` ou `TestRestTemplate` | integração | T01.3 |
| `MigracaoV1Test`: e-mail duplicado (inclusive com caixa diferente) é rejeitado | integração | T03.3, T05.2 |
| `MigracaoV1Test`: perfil fora da lista é rejeitado | integração | T03.4, T05.2 |
| `MigracaoV1Test`: `tenant_id` nulo rejeitado para `ADMIN` e `USUARIO`, aceito para `PLATFORM_ADMIN` | integração | T03.3, T05.2 |
| `MigracaoV1Test`: segunda execução do `Flyway.migrate()` aplica 0 migrations e o schema não muda | integração | T03.5 |
| `MigracaoV1Test`: conectado como papel da aplicação, `INSERT` e `SELECT` funcionam e `CREATE TABLE` e `DROP TABLE` falham | integração | T02.4 |
| `TratamentoErrosTest` com `@WebMvcTest` e um controller de teste: corpo inválido retorna 400 com `erros[]`, status, título e detalhe | slice MVC | T04.1, T04.2, T04.6 |
| `TratamentoErrosTest`: rota inexistente retorna 404 em `ProblemDetail` | slice MVC | T04.1, T04.3, T04.6 |
| `TratamentoErrosTest`: controller que lança `RuntimeException("segredo")` retorna 500 sem a palavra "segredo" nem stack trace | slice MVC | T04.3 |
| `GET /v3/api-docs` retorna 200 e `GET /swagger-ui.html` redireciona para a interface | integração | T04.4 |
| `OpenApiExportTest` (só com `-Dopenapi.export=true`) | procedimento | T04.5 |

Verificações manuais, com o resultado real mostrado ao fechar o E1:

- `podman compose up -d`, `podman compose down` e nova subida mantendo os dados (T02.1, T02.5).
- `.\mvnw.cmd spring-boot:run` conectando ao banco do Compose com o `.env` local (T02.3).
- `.\mvnw.cmd clean verify` no terminal com JDK 21 (T01.2).
- Primeira execução do workflow no GitHub (T05.4, T05.5).

Convenções: JUnit 5 e AssertJ, nomes de método descrevendo o comportamento, classes `*Test`, sem dependência de ordem entre testes e sem H2.

## Riscos e pontos abertos

- Testcontainers sobre Podman no Windows pode exigir ajuste de socket ou do Ryuk. Será verificado no início do T05 e reportado antes de seguir.
- O springdoc 3.3.1 precisa ser confirmado funcionando com o Boot 4.2.1 (mensagem no T01).
- O tipo de id `uuid` é minha escolha. Se preferir `bigint` com identity, a única mudança é na migration V1 e nas permissões de sequence.
- O volume do PostgreSQL criado antes do script de init não terá o papel da aplicação.
