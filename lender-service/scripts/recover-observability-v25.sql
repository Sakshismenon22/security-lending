\set ON_ERROR_STOP on

BEGIN;

-- Prevent a concurrent Flyway migration from changing history during recovery.
LOCK TABLE flyway_schema_history IN ACCESS EXCLUSIVE MODE;

DO $$
BEGIN
    IF (SELECT count(*) FROM flyway_schema_history WHERE version = '25') <> 1
        OR NOT EXISTS (
            SELECT 1 FROM flyway_schema_history
            WHERE version = '25' AND success AND type = 'SQL'
              AND (
                  (script = 'V25__outbox_trace_context.sql' AND checksum = -886746472)
                  OR
                  (script = 'V25__link_returns_to_margin_calls.sql' AND checksum = 1245003048)
              )
        )
    THEN
        RAISE EXCEPTION 'Unexpected lender Flyway V25 history. Recovery cancelled.';
    END IF;
END
$$;

SELECT EXISTS (
    SELECT 1 FROM flyway_schema_history
    WHERE version = '25' AND script = 'V25__outbox_trace_context.sql'
) AS needs_recovery \gset

\if :needs_recovery
    \ir ../src/main/resources/db/migration/V25__link_returns_to_margin_calls.sql

    UPDATE flyway_schema_history
    SET description = 'link returns to margin calls',
        script = 'V25__link_returns_to_margin_calls.sql',
        checksum = 1245003048
    WHERE version = '25';
\endif

COMMIT;
