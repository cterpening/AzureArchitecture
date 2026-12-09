\set ON_ERROR_STOP on
-- Run on the postgres database as the configured Microsoft Entra administrator.
SELECT pg_catalog.pgaadauth_create_principal_with_oid(
    :'app_name', :'app_oid', 'service', false, false
) WHERE NOT EXISTS (
    SELECT FROM pg_catalog.pgaadauth_list_principals(false)
        AS p(role_name, kind, oid, tenant, mfa, admin)
    WHERE p.role_name = :'app_name' AND p.kind = 'service'
      AND p.oid = :'app_oid' AND p.admin = 0
);
\connect catalog
\ir schema.sql
GRANT CONNECT ON DATABASE catalog TO :"app_name";
GRANT USAGE ON SCHEMA public TO :"app_name";
GRANT SELECT, INSERT, UPDATE, DELETE ON cache_items, cache_invalidations TO :"app_name";
