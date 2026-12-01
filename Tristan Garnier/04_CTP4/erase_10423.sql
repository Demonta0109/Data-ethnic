-- CTP 4 - Exercise 4: erase customer 10423 (request DSAR-2026-014, Camille Rousseau) - GDPR art. 17
-- Run as shopfast_admin:
--   Get-Content erase_10423.sql | docker exec -i shopfast-db psql -U shopfast_admin -d shopfast -v ON_ERROR_STOP=1
-- One transaction: if any step fails, NOTHING is changed.
-- The log contains NO personal data: no name, no email, no customer id - only request id, table, action, row count.

BEGIN;

-- 0. Audit log (created once)
CREATE SCHEMA IF NOT EXISTS governance;
CREATE TABLE IF NOT EXISTS governance.erasure_log (
    log_id        serial PRIMARY KEY,
    request_id    text        NOT NULL,
    table_name    text        NOT NULL,
    action        text        NOT NULL,   -- DELETE / ANONYMISE / KEEP
    rows_affected int         NOT NULL,
    legal_basis   text,
    executed_by   text        NOT NULL DEFAULT current_user,
    executed_at   timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON SCHEMA governance FROM PUBLIC;

-- 1. Identify ALL her accounts (id given + same email + same phone with same last name), in a temp table
--    that disappears at COMMIT -> the ids never reach the log.
CREATE TEMP TABLE target_ids ON COMMIT DROP AS
SELECT DISTINCT customer_id
FROM raw.customers
WHERE customer_id = '10423'
   OR lower(trim(email)) = 'camille.rousseau@orange.fr'
   OR (right(regexp_replace(phone, '\D', '', 'g'), 9) = '612489327' AND lower(trim(last_name)) = 'rousseau');

CREATE TEMP TABLE target_emails ON COMMIT DROP AS
SELECT DISTINCT lower(trim(email)) AS email
FROM raw.customers WHERE customer_id IN (SELECT customer_id FROM target_ids) AND email IS NOT NULL;

-- Safety net: we expect exactly her 2 accounts (10423 + 11233). Anything else -> abort, a human checks.
DO $$ BEGIN
  IF (SELECT count(*) FROM target_ids) <> 2 THEN
    RAISE EXCEPTION 'Expected 2 accounts, found % - check identification before erasing', (SELECT count(*) FROM target_ids);
  END IF;
END $$;

-- 2. Marketing export: DELETE (consent withdrawn + art. 21 objection)
WITH d AS (
  DELETE FROM raw.marketing_campaign_export
  WHERE customer_id IN (SELECT customer_id FROM target_ids)
     OR lower(trim(email)) IN (SELECT email FROM target_emails)
  RETURNING 1)
INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
SELECT 'DSAR-2026-014', 'raw.marketing_campaign_export', 'DELETE', count(*), 'art. 17.1.b (consent withdrawn) + art. 21.3' FROM d;

-- 3. Support tickets: DELETE her tickets (no legal obligation to keep them)
WITH d AS (
  DELETE FROM raw.support_tickets
  WHERE customer_id IN (SELECT customer_id FROM target_ids)
  RETURNING 1)
INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
SELECT 'DSAR-2026-014', 'raw.support_tickets', 'DELETE', count(*), 'art. 17.1.a (no longer necessary)' FROM d;

-- 3b. Tickets of OTHER customers that mention her (email, full name or phone in free text): redact the mention only
WITH u AS (
  UPDATE raw.support_tickets t
  SET message     = regexp_replace(regexp_replace(regexp_replace(coalesce(message, ''),     'camille\.rousseau@orange\.fr', '<EMAIL>', 'gi'), 'camille\s+rousseau', '<PERSON>', 'gi'), '(\+33[\s.]?|0)6[\s.]?12[\s.]?48[\s.]?93[\s.]?27', '<PHONE>', 'g'),
      agent_notes = regexp_replace(regexp_replace(regexp_replace(coalesce(agent_notes, ''), 'camille\.rousseau@orange\.fr', '<EMAIL>', 'gi'), 'camille\s+rousseau', '<PERSON>', 'gi'), '(\+33[\s.]?|0)6[\s.]?12[\s.]?48[\s.]?93[\s.]?27', '<PHONE>', 'g')
  WHERE coalesce(message, '') || ' ' || coalesce(agent_notes, '') ~* '(camille\.rousseau@orange\.fr|camille\s+rousseau|(\+33[\s.]?|0)6[\s.]?12[\s.]?48[\s.]?93[\s.]?27)'
  RETURNING 1)
INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
SELECT 'DSAR-2026-014', 'raw.support_tickets (mentions in other tickets)', 'ANONYMISE', count(*), 'art. 17.1.a' FROM u;

-- 4. Payments: KEEP amounts/dates (accounting, 10 years) but remove card_last4 (not needed for accounting)
WITH u AS (
  UPDATE raw.payments SET card_last4 = NULL
  WHERE order_id IN (SELECT order_id FROM raw.orders WHERE customer_id IN (SELECT customer_id FROM target_ids))
  RETURNING 1)
INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
SELECT 'DSAR-2026-014', 'raw.payments (card_last4 removed, amounts kept)', 'ANONYMISE', count(*),
       'art. 17.3.b legal obligation - Code de commerce L123-22 (10 years)' FROM u;

-- 5. Orders: KEEP (accounting records, 10 years) - nothing changed, but the decision is logged
INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
SELECT 'DSAR-2026-014', 'raw.orders', 'KEEP', count(*),
       'art. 17.3.b legal obligation - Code de commerce L123-22 (10 years)'
FROM raw.orders WHERE customer_id IN (SELECT customer_id FROM target_ids);

-- 6. Customer accounts: ANONYMISE (row kept as an empty shell so orders keep a valid key)
WITH u AS (
  UPDATE raw.customers
  SET first_name = NULL, last_name = NULL, email = NULL, phone = NULL, birth_date = NULL,
      address = NULL, city = NULL, postal_code = NULL, signup_date = NULL, marketing_consent = 'false'
  WHERE customer_id IN (SELECT customer_id FROM target_ids)
  RETURNING 1)
INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
SELECT 'DSAR-2026-014', 'raw.customers', 'ANONYMISE', count(*), 'art. 17.1.a' FROM u;

-- 7. Analytics copy: same treatment (or re-run 00_setup_analytics.sql, which rebuilds it from the cleaned raw)
WITH u AS (
  UPDATE analytics.customers
  SET first_name = NULL, last_name = NULL, email = NULL, phone = NULL, birth_year = NULL,
      city = NULL, postal_code = NULL, has_marketing_consent = false
  WHERE customer_id::text IN (SELECT customer_id FROM target_ids)
  RETURNING 1)
INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
SELECT 'DSAR-2026-014', 'analytics.customers', 'ANONYMISE', count(*), 'art. 17.1.a' FROM u;

INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
SELECT 'DSAR-2026-014', 'analytics.orders', 'KEEP', count(*),
       'art. 17.3.b legal obligation - Code de commerce L123-22 (10 years)'
FROM analytics.orders WHERE customer_id::text IN (SELECT customer_id FROM target_ids);

COMMIT;

-- 8. VERIFICATION (after COMMIT) - every "remaining" count must be 0
SELECT 'raw.customers'                AS place, count(*) AS remaining FROM raw.customers
 WHERE lower(trim(email)) = 'camille.rousseau@orange.fr' OR (lower(trim(first_name)) = 'camille' AND lower(trim(last_name)) = 'rousseau')
    OR right(regexp_replace(phone, '\D', '', 'g'), 9) = '612489327'
UNION ALL
SELECT 'raw.marketing_campaign_export', count(*) FROM raw.marketing_campaign_export
 WHERE lower(trim(email)) = 'camille.rousseau@orange.fr' OR customer_id IN ('10423', '11233')
UNION ALL
SELECT 'raw.support_tickets', count(*) FROM raw.support_tickets
 WHERE customer_id IN ('10423', '11233')
    OR coalesce(message, '') || ' ' || coalesce(agent_notes, '') ~* '(camille\.rousseau@orange\.fr|camille\s+rousseau|(\+33[\s.]?|0)6[\s.]?12[\s.]?48[\s.]?93[\s.]?27)'
UNION ALL
SELECT 'raw.payments card_last4', count(*) FROM raw.payments
 WHERE card_last4 IS NOT NULL AND order_id IN (SELECT order_id FROM raw.orders WHERE customer_id IN ('10423', '11233'))
UNION ALL
SELECT 'analytics.customers', count(*) FROM analytics.customers
 WHERE email = 'camille.rousseau@orange.fr' OR (lower(first_name) = 'camille' AND lower(last_name) = 'rousseau');

-- The proof: the log (no personal data in it)
SELECT log_id, request_id, table_name, action, rows_affected, legal_basis, executed_by, executed_at
FROM governance.erasure_log WHERE request_id = 'DSAR-2026-014' ORDER BY log_id;
