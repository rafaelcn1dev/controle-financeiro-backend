# T03: Flyway e migrations iniciais

Registro do que foi feito na tarefa T03 da spec `e1-fundacao`, na branch `feat/T03-flyway-migrations`.

## O que mudou

| Arquivo | Mudança |
|---|---|
| `pom.xml` | Adicionados `spring-boot-starter-data-jpa`, `spring-boot-starter-flyway`, `flyway-database-postgresql`, `postgresql` (runtime) e os starters de teste `spring-boot-starter-data-jpa-test` e `spring-boot-starter-flyway-test`. Nenhuma versão foi fixada à mão: todas vêm do parent do Spring Boot 4.2.1 (Flyway 12.11.0, driver PostgreSQL 42.7.15). |
| `src/main/resources/application.properties` | Datasource com o papel da aplicação, Flyway com o usuário dono, placeholder `app_user`, `ddl-auto=validate` e `open-in-view=false`. O `.env` é lido por `spring.config.import=optional:file:.env[.properties]`. |
| `src/main/resources/db/migration/V1__tenant_e_usuario.sql` | Grants para o papel da aplicação, tabelas `tenant` e `usuario`, constraints e índices. |

## Como funciona

A aplicação usa duas conexões:

- **Flyway** conecta como dono (`DB_OWNER_USER`), aplica as migrations e concede DML ao papel da aplicação.
- **Pool da aplicação** conecta como `DB_APP_USER`, que só tem `SELECT`, `INSERT`, `UPDATE` e `DELETE`. Como o dono de uma tabela ignora o RLS, manter a aplicação fora da posse prepara o T09.

Usuários e senhas não têm valor padrão. Se faltar uma variável, a aplicação não sobe. Só `DB_HOST` (`localhost`) e `DB_PORT` (`5432`) têm padrão. Variáveis reais do ambiente têm precedência sobre o `.env`.

## Schema da V1

- `tenant`: `id` (uuid, `gen_random_uuid()`), `nome`, `ativo`.
- `usuario`: `id` (uuid), `tenant_id` (FK para `tenant`), `email`, `senha_hash`, `perfil`, `ativo`.
- `ck_usuario_perfil`: `perfil` só aceita `PLATFORM_ADMIN`, `ADMIN` e `USUARIO`.
- `ck_usuario_tenant_obrigatorio`: `tenant_id` só pode ser nulo para `PLATFORM_ADMIN`.
- `uq_usuario_email`: índice único em `lower(email)`, então `A@x.com` e `a@x.com` são a mesma conta.
- `ix_usuario_tenant`: índice em `usuario.tenant_id`.

Convenção para os próximos épicos: nome `V{n}__descricao.sql`, nunca editar migration já aplicada, e toda tabela com `tenant_id` nasce na migration do seu épico.

## Como foi verificado

Contra o PostgreSQL do Compose:

- Primeira partida: o Flyway aplicou a V1 e o Hibernate validou sem erro. `/actuator/health` retornou `UP`.
- Segunda partida: o Flyway informou que o schema está atualizado e não aplicou nada.
- `flyway_schema_history` tem a versão 1 com `success = t`.
- Como `cf_app`, `INSERT` e `SELECT` em `tenant` funcionam e `CREATE TABLE` falha com `permission denied for schema public`.
- `.\mvnw.cmd clean verify` passou com 2 testes.

## Pendências e observações

- Até o T05, os testes de contexto dependem do banco do Compose ligado e do `.env` local. O T05 troca isso pelo Testcontainers.
- Os testes das constraints (e-mail duplicado, perfil inválido, `tenant_id` nulo) ficam no `MigracaoV1Test`, do T05.
- O tipo `uuid` para os ids é escolha do design, já que `docs/requisitos.md` não define o tipo. Mudar para `bigint` afeta só a V1.
- Se o volume do Compose foi criado antes do script de init, o papel da aplicação não existe e o `GRANT` da V1 falha. Recrie o volume com `podman compose down -v`.
