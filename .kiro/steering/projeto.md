---
inclusion: always
---

# Projeto controle-financeiro

Sistema multi-tenant para várias pessoas ou famílias controlarem compras, contas, parcelas e receitas. Cada tenant só vê os próprios dados.

## Repositórios

Ficam em `C:\dev\controle-financeiro`:

- Raiz: `docs/requisitos.md` (domínio, regras RN01 a RN13, backlog T01 a T29) e `docs/api/openapi.json` (contrato entre back e front). O `openapi.json` ainda não existe.
- `controle-financeiro-backend`: Java 21, Spring Boot 4, Maven, PostgreSQL.
- `controle-financeiro-frontend`: Angular 21. Até o momento só tem os arquivos de configuração e o `AGENTS.md`, sem projeto Angular.

Para qualquer pergunta sobre o projeto, ler `docs/requisitos.md` e o `AGENTS.md` do lado em questão. Se a pergunta tocar o outro lado, ler também a spec e o `AGENTS.md` dele.

O caminho `../docs/requisitos.md` fica fora da raiz do workspace, então o steering não consegue incluí-lo por referência. Ler o arquivo direto quando precisar.

## Perfis

- `PLATFORM_ADMIN`: cria tenants e o primeiro ADMIN. É criado no bootstrap por variável de ambiente e tem `tenant_id` nulo.
- `ADMIN`: gerencia os usuários do tenant.
- `USUARIO`: uso comum.

E-mail é único no sistema. Usuário (login) é diferente de Pessoa (quem comprou).

## Pontos que exigem cuidado

- RN05: antes de implementar, confirmar com o usuário o caso da compra feita no próprio dia do fechamento da fatura.
- RN09: acesso a ID de outro tenant retorna 404.
- O tenant vem só do JWT. Row Level Security é a segunda barreira, e a variável do tenant é definida por transação para não vazar pelo pool.
- O isolamento entre tenants precisa estar testado (T11) antes de qualquer CRUD.

## Ordem do backlog

E1, E2, E3, T16 e T28 (com TDD), T17, T18, E5, E6.
