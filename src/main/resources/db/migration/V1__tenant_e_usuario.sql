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
