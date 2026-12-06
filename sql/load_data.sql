-- =====================================================================
-- load_data.sql : bulk-load the synthetic CSVs with COPY, then attach
-- placeholder images to 3 houses with \lo_import.
--
-- Run from the project root (run_all.sh does this):
--     psql -d realestate_g2 -f sql/load_data.sql
-- \copy is psql's client-side form of COPY ... FROM STDIN, so the files
-- are read from your machine and no superuser rights are needed.
-- =====================================================================
\set ON_ERROR_STOP on

\copy agent    FROM 'data/agent.csv'    WITH (FORMAT csv, HEADER true)
\copy buyer    FROM 'data/buyer.csv'    WITH (FORMAT csv, HEADER true)
\copy seller   FROM 'data/seller.csv'   WITH (FORMAT csv, HEADER true)
\copy property FROM 'data/property.csv' WITH (FORMAT csv, HEADER true)
\copy listing  FROM 'data/listing.csv'  WITH (FORMAT csv, HEADER true)
\copy sale     FROM 'data/sale.csv'     WITH (FORMAT csv, HEADER true)

-- The CSVs carry explicit ids, so move each SERIAL sequence past them.
SELECT setval('agent_agent_id_seq',       (SELECT MAX(agent_id)    FROM agent));
SELECT setval('buyer_buyer_id_seq',       (SELECT MAX(buyer_id)    FROM buyer));
SELECT setval('seller_seller_id_seq',     (SELECT MAX(seller_id)   FROM seller));
SELECT setval('property_property_id_seq', (SELECT MAX(property_id) FROM property));
SELECT setval('listing_listing_id_seq',   (SELECT MAX(listing_id)  FROM listing));
SELECT setval('sale_sale_id_seq',         (SELECT MAX(sale_id)     FROM sale));

-- ---------------------------------------------------------------------
-- Images: 3 houses, including the most expensive one (property 1).
-- \lo_import stores the file as a large object and sets :LASTOID.
-- ---------------------------------------------------------------------
\lo_import 'data/images/house_1.png'
UPDATE property SET image = :LASTOID WHERE property_id = 1;

\lo_import 'data/images/house_2.png'
UPDATE property SET image = :LASTOID WHERE property_id = 2;

\lo_import 'data/images/house_19.png'
UPDATE property SET image = :LASTOID WHERE property_id = 19;
