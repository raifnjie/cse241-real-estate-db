-- =====================================================================
-- tests.sql : check that the constraints and trigger reject bad data.
-- Each test tries an invalid change and expects a specific error.
-- Everything runs inside a transaction that is rolled back, so the
-- data is left exactly as loaded. Prints PASS lines; stops on a FAIL.
-- =====================================================================
\set ON_ERROR_STOP on
BEGIN;

CREATE FUNCTION pg_temp.expect_error(label text, stmt text, want_state text)
RETURNS void AS $$
BEGIN
    EXECUTE stmt;
    RAISE EXCEPTION 'FAIL: % (statement was accepted)', label;
EXCEPTION
    WHEN OTHERS THEN
        IF SQLERRM LIKE 'FAIL:%' THEN RAISE; END IF;
        IF SQLSTATE <> want_state THEN
            RAISE EXCEPTION 'FAIL: % (expected SQLSTATE %, got %: %)',
                label, want_state, SQLSTATE, SQLERRM;
        END IF;
        RAISE NOTICE 'PASS: % -> %', label, SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- Trigger: a sale cannot close before the listing date (listing 8 listed 2005-01-10).
SELECT pg_temp.expect_error('sale_date before list_date',
  $q$INSERT INTO sale (listing_id, buyer_id, selling_agent_id, sale_price, sale_date)
     VALUES (8, 1, 3, 230000, DATE '2004-12-01')$q$, 'P0001');

-- Trigger also guards UPDATEs of an existing sale.
SELECT pg_temp.expect_error('update sale_date to before list_date',
  $q$UPDATE sale SET sale_date = DATE '1999-01-01' WHERE sale_id = 1$q$, 'P0001');

-- UNIQUE sale.listing_id: a listing closes in at most one sale.
SELECT pg_temp.expect_error('second sale for the same listing',
  $q$INSERT INTO sale (listing_id, buyer_id, selling_agent_id, sale_price, sale_date)
     SELECT listing_id, 1, selling_agent_id, 100000, sale_date FROM sale WHERE sale_id = 1$q$, '23505');

-- CHECK constraints
SELECT pg_temp.expect_error('negative list price',
  $q$UPDATE listing SET list_price = -5 WHERE listing_id = 8$q$, '23514');
SELECT pg_temp.expect_error('zero sale price',
  $q$UPDATE sale SET sale_price = 0 WHERE sale_id = 1$q$, '23514');
SELECT pg_temp.expect_error('invalid listing status',
  $q$UPDATE listing SET status = 'available' WHERE listing_id = 8$q$, '23514');

-- Foreign keys
SELECT pg_temp.expect_error('sale with unknown buyer',
  $q$INSERT INTO sale (listing_id, buyer_id, selling_agent_id, sale_price, sale_date)
     VALUES (8, 99999, 3, 230000, DATE '2005-04-01')$q$, '23503');
SELECT pg_temp.expect_error('listing with unknown agent',
  $q$INSERT INTO listing (property_id, seller_id, agent_id, list_price, list_date)
     VALUES (1, 1, 99999, 100000, DATE '2005-01-01')$q$, '23503');
SELECT pg_temp.expect_error('delete an agent who has listings',
  $q$DELETE FROM agent WHERE agent_id = 1$q$, '23503');

-- NOT NULL selling agent
SELECT pg_temp.expect_error('sale without a selling agent',
  $q$INSERT INTO sale (listing_id, buyer_id, sale_price, sale_date)
     VALUES (8, 1, 230000, DATE '2005-04-01')$q$, '23502');

-- A sale with no buyer's agent (NULL) is allowed.
INSERT INTO sale (listing_id, buyer_id, selling_agent_id, buyer_agent_id, sale_price, sale_date)
VALUES (8, 1, 3, NULL, 230000, DATE '2005-04-01');
\echo 'PASS: sale with no buyer''s agent (NULL buyer_agent_id) accepted'

ROLLBACK;

-- Rolled-back inserts still consume sequence values; put them back so the
-- next real sale/listing gets the next id in order.
SELECT setval('sale_sale_id_seq',       (SELECT MAX(sale_id)    FROM sale))    \g /dev/null
SELECT setval('listing_listing_id_seq', (SELECT MAX(listing_id) FROM listing)) \g /dev/null
