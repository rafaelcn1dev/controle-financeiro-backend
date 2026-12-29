# T02: Compose com PostgreSQL

Registro do que foi feito na tarefa T02 da spec `e1-fundacao`, na branch `feat/T02-compose-postgres`.

## O que mudou

| Arquivo | Mudança |
|---|---|
| `compose.yaml` | Serviço `postgres` com a imagem `postgres:18`, volume nomeado `pgdata`, healthcheck com `pg_isready` e o diretório `compose/initdb` montado como somente leitura. Todas as variáveis usam `${VAR:?mensagem}`, então a falta de uma delas falha com mensagem clara. |
| `compose/initdb/01-app-role.sh` | Cria o papel da aplicação com `LOGIN` e sem `SUPERUSER`, `CREATEDB`, `CREATEROLE` nem `BYPASSRLS`. |
| `.env.example` | Variáveis `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_OWNER_USER`, `DB_OWNER_PASSWORD`, `DB_APP_USER` e `DB_APP_PASSWORD`, com senhas de exemplo. |
| `.gitattributes` | Linha `*.sh text eol=lf`, para o script rodar no container Linux mesmo com checkout no Windows. |

O `.env` real fica fora do Git (já estava no `.gitignore`).

## Como usar

1. Copie `.env.example` para `.env` e troque as senhas.
2. Suba o banco com `podman compose up -d`.
3. Pare com `podman compose down`. Os dados ficam no volume `pgdata`. Só `podman compose down -v` apaga os dados.

O script de init roda apenas na primeira inicialização do volume. Se o volume já existia antes do script, o papel da aplicação não será criado, e é preciso recriar o volume com `down -v`.

## Como foi verificado

- O container ficou `healthy` e a porta 5432 foi publicada.
- O papel `cf_app` existe com `rolsuper`, `rolcreatedb`, `rolcreaterole` e `rolbypassrls` falsos. Ele conecta com a própria senha, e `CREATE TABLE` como `cf_app` falha com `permission denied for schema public`.
- Uma linha criada pelo dono continuou lá depois de `podman compose down` e `up -d`.
- Sem `DB_PORT`, `podman compose config` falha com `required variable DB_PORT is missing a value`.

## Decisões

- **Volume em `/var/lib/postgresql`:** o design previa `/var/lib/postgresql/data`. Na imagem 18 o `PGDATA` passou a ser `/var/lib/postgresql/18/docker` e o `VOLUME` declarado é `/var/lib/postgresql`. Montar em `/data` deixaria os dados em um volume anônimo, perdido ao recriar o container. O `design.md` foi corrigido.
- **Major fixada em 18:** evita subir para a 19 sozinho, cujo volume não é compatível.
- **Senha do papel via variáveis do `psql`:** o script usa `-v app_user` e `-v app_pass` com `:"app_user"` e `:'app_pass'`. O `psql` escapa as aspas, então a senha não é interpolada pelo shell dentro do SQL.

## Ambiente

- O `podman compose` só repassa para um provider externo e nenhum estava instalado. Foi baixado o `docker-compose` v5.8.1 em modo portátil, em `C:\dev\tools\compose`. O `C:\dev\tools\use-compose.ps1` o coloca no PATH só na sessão, sem alterar o sistema.
- Carregar com `Get-Content C:\dev\tools\use-compose.ps1 | Invoke-Expression`.
