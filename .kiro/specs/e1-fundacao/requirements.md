# E1 Fundação (backend): requisitos

Escopo: T01 a T05 do lado backend. Regras e backlog completos em `../../../../docs/requisitos.md`. O lado Angular do T01 está na spec do frontend.

## Decisões já tomadas

- CI no GitHub Actions.
- Testcontainers rodando sobre Podman. Se não funcionar no Windows, o problema é reportado antes de seguir.
- Migrations do E1 criam só `tenant` e `usuario`. Cada épico seguinte traz as suas tabelas.
- Ambiente só por sessão de terminal: `. C:\dev\tools\use-java21.ps1`.

## Fora do escopo

Login, JWT, regras de tenant e RLS (E2), e qualquer CRUD de domínio (E3 em diante).

## T01 Projeto Spring Boot

Como desenvolvedor, quero o projeto criado e iniciando, para construir o resto sobre ele.

1. O projeto usa Java 21, Spring Boot 4.x estável, Maven com wrapper e pacotes por feature (`auth`, `credor`, `pessoa`, `grupo`, `receita`, `compra`, `lancamento`, `shared`).
2. `.\mvnw.cmd clean verify` termina com sucesso no terminal com o JDK 21 da sessão.
3. A aplicação sobe com `.\mvnw.cmd spring-boot:run` e responde em um endpoint de saúde.
4. Nenhuma versão é fixada sem ter sido confirmada como existente e estável. Nenhuma API depreciada é usada.
5. O `AGENTS.md` do projeto mantém os comandos corretos.

## T02 Compose com PostgreSQL

Como desenvolvedor, quero o banco local subindo com um comando, para rodar a aplicação.

1. `podman compose up -d` sobe um PostgreSQL com volume persistente.
2. Usuário, senha, nome do banco e porta vêm de variáveis de ambiente. O `.env.example` é versionado e o `.env` fica fora do Git.
3. A aplicação conecta ao banco usando as mesmas variáveis.
4. A aplicação conecta com um usuário que não é dono das tabelas. O dono executa as migrations. Isso prepara o RLS do T09.
5. `podman compose down` encerra tudo sem perder os dados do volume.

## T03 Flyway e migrations iniciais

Como desenvolvedor, quero o schema versionado, para que qualquer ambiente chegue ao mesmo estado.

1. O Flyway executa as migrations ao iniciar a aplicação.
2. A migration V1 cria `tenant` (id, nome, ativo) e `usuario` (id, tenant_id, email, senha_hash, perfil, ativo), conforme `docs/requisitos.md`.
3. O e-mail do usuário é único no sistema inteiro. `tenant_id` pode ser nulo somente para o perfil `PLATFORM_ADMIN`, garantido por restrição no banco.
4. O perfil aceita só `PLATFORM_ADMIN`, `ADMIN` e `USUARIO`, garantido por restrição no banco.
5. Rodar a aplicação duas vezes seguidas não altera o schema nem gera erro.
6. O Hibernate não cria nem altera tabelas; só valida o schema.

## T04 Erros, validação e OpenAPI

Como consumidor da API, quero erros padronizados e documentação, para integrar com segurança.

1. Todo erro da API responde em `ProblemDetail` (RFC 9457), com status, título e detalhe.
2. Erros de Bean Validation listam os campos inválidos e suas mensagens.
3. Recurso inexistente responde 404 e exceção inesperada responde 500, sem expor stack trace nem dados internos.
4. O springdoc publica a documentação OpenAPI e a interface de consulta.
5. Existe um procedimento para gerar `docs/api/openapi.json` na raiz a partir da aplicação, sem editar o arquivo à mão.
6. Existe um teste que verifica o formato de erro de validação e o de 404.

## T05 Testcontainers e CI

Como desenvolvedor, quero testes de integração contra PostgreSQL real e uma pipeline, para detectar regressões cedo.

1. Os testes de integração sobem um PostgreSQL com Testcontainers, aplicam as migrations e passam em `.\mvnw.cmd verify` rodando sobre o Podman.
2. Existe ao menos um teste de integração que valida as constraints do T03 (e-mail duplicado, perfil inválido, `tenant_id` nulo para perfil comum).
3. Os testes não dependem do banco do Compose nem de dados deixados por execuções anteriores.
4. O workflow do GitHub Actions roda `./mvnw verify` com JDK 21 em cada push e pull request.
5. O workflow não contém segredos. Qualquer credencial usa variáveis do repositório.

## Definição de pronto do E1 (backend)

- `.\mvnw.cmd clean verify` passa localmente, com o resultado real mostrado.
- A aplicação sobe com o banco do Compose e as migrations aplicadas.
- Cada tarefa tem branch própria (`feat/T0x-...`), commit com o ID e aprovação sua antes do commit.
