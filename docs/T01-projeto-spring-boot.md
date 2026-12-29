# T01: projeto Spring Boot

Registro do que foi feito na tarefa T01 da spec `e1-fundacao`, na branch `feat/T01-projeto-spring-boot`.

## O que mudou

| Arquivo | Mudança |
|---|---|
| `pom.xml` | Adicionada a dependência `org.springdoc:springdoc-openapi-starter-webmvc-ui` na versão `3.3.1`. É a única versão fixada à mão, porque o parent do Spring Boot não a gerencia. |
| `src/main/resources/application.properties` | Expõe só o endpoint `health` do Actuator e esconde os detalhes dos componentes (`show-details=never`). |
| `src/test/java/com/rafaelcn1dev/controlefinanceiro/ActuatorHealthTest.java` | Teste de integração que chama `GET /actuator/health` e espera status 200 com `status` igual a `UP`. |
| `.kiro/specs/e1-fundacao/tasks.md` e `tasks.meta.json` | Controle de andamento das tarefas da spec. |

## Como foi verificado

- `.\mvnw.cmd clean verify` terminou com BUILD SUCCESS no JDK 21. Foram 2 testes, sem falhas: `ActuatorHealthTest` e `ControleFinanceiroBackendApplicationTests`.
- O springdoc 3.3.1 funciona com o Spring Boot 4.2.1. Com a aplicação no ar, `GET /v3/api-docs` respondeu 200 (OpenAPI 3.1.0, sem caminhos porque ainda não há controllers) e `GET /swagger-ui.html` redirecionou para `/swagger-ui/index.html`.
- `.\mvnw.cmd spring-boot:run` sobe em cerca de 2 s sem banco, e `GET /actuator/health` retorna `{"status":"UP"}`.
- Versões confirmadas com `dependency:tree`: Spring Boot 4.2.1, Spring Framework 7.1.1, Tomcat 11.0.30.

## Decisões

- JPA, Flyway, PostgreSQL e Testcontainers não entraram no T01. Sem datasource configurado, o `clean verify` não passaria com essas dependências. Elas entram no T03 (banco) e no T05 (Testcontainers).
- O `AGENTS.md` não foi alterado. As linhas sobre `podman compose` e Testcontainers descrevem o estado-alvo e passam a valer no T02 e no T05.

## Observações do ambiente

- O script `C:\dev\tools\use-java21.ps1` não roda com `. C:\dev\tools\use-java21.ps1` quando a política de execução do PowerShell bloqueia scripts não assinados. Nesse caso, usar `Get-Content C:\dev\tools\use-java21.ps1 | Invoke-Expression`, só na sessão do terminal. Sem isso, o `java` do PATH é o 1.8.
- Em PowerShell, argumentos `-D` do Maven precisam de aspas simples, por exemplo `.\mvnw.cmd test '-Dtest=ActuatorHealthTest'`.
- O Maven mostra o aviso `The requested profile "nexus" could not be activated`. O profile vem de um `settings.xml` local e o aviso não afeta o build.
