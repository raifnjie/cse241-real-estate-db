-- =====================================================================
-- queries.sql : assignment queries (a)-(g) plus extra queries.
--
-- Run after schema.sql and load_data.sql, from the project root:
--     psql -d realestate_g2 -f sql/queries.sql
--
-- "For sale" means a listing with status = 'active'.
-- Queries (f) and (g) change data. They are written to be safe to run
-- again: (f) only sells listing 8 while it is still available, and (g)
-- skips the insert if the agent's email already exists.
--
-- The "-- @query" / "-- @english" lines are read by scripts/make_writeup.py
-- to build docs/WRITEUP.md; psql treats them as ordinary comments.
-- =====================================================================

-- @query a
-- @english Find the addresses of homes for sale in the city "Bethlehem" with an asking price between $200,000 and $250,000.
SELECT p.street, p.city, p.state, p.zip, l.list_price
FROM property p
JOIN listing  l ON l.property_id = p.property_id
WHERE p.city = 'Bethlehem'
  AND l.status = 'active'
  AND l.list_price BETWEEN 200000 AND 250000
ORDER BY l.list_price;

-- @query b
-- @english Find the addresses of homes for sale in the "Parkland" school district with 4 or more bedrooms and no swimming pool.
SELECT p.street, p.city, p.state, p.zip, p.bedrooms, p.has_pool, l.list_price
FROM property p
JOIN listing  l ON l.property_id = p.property_id
WHERE p.school_district = 'Parkland'
  AND p.bedrooms >= 4
  AND p.has_pool = FALSE
  AND l.status = 'active'
ORDER BY l.list_price;

-- @query c
-- @english Find the name of the agent who sold the most property in 2004, measured by total dollar value of sales (ties would all be listed).
WITH totals AS (
    SELECT selling_agent_id, COUNT(*) AS homes_sold, SUM(sale_price) AS total_sales
    FROM sale
    WHERE sale_date >= DATE '2004-01-01' AND sale_date < DATE '2005-01-01'
    GROUP BY selling_agent_id
)
SELECT a.first_name, a.last_name, t.homes_sold, t.total_sales
FROM totals t
JOIN agent  a ON a.agent_id = t.selling_agent_id
WHERE t.total_sales = (SELECT MAX(total_sales) FROM totals);

-- @query d
-- @english For each agent, compute the average selling price of the properties they sold in 2004 and the average number of days those properties were on the market (sale date minus the listing date). Agents with no 2004 sales are shown with empty averages.
SELECT a.agent_id,
       a.first_name || ' ' || a.last_name           AS agent,
       COUNT(s.sale_id)                             AS sold_2004,
       ROUND(AVG(s.sale_price), 2)                  AS avg_sale_price,
       ROUND(AVG(s.sale_date - l.list_date), 1)     AS avg_days_on_market
FROM agent a
LEFT JOIN sale s
       ON s.selling_agent_id = a.agent_id
      AND s.sale_date >= DATE '2004-01-01' AND s.sale_date < DATE '2005-01-01'
LEFT JOIN listing l ON l.listing_id = s.listing_id
GROUP BY a.agent_id, a.first_name, a.last_name
ORDER BY avg_sale_price DESC NULLS LAST;

-- @query e
-- @english Show a picture of the most expensive house(s) in the database. A house's price is its sale price if its latest listing sold, otherwise its latest asking price. The image is a large object; psql's \lo_export writes it to output/most_expensive_house.png.
WITH latest AS (
    SELECT DISTINCT ON (l.property_id)
           l.property_id, COALESCE(s.sale_price, l.list_price) AS price
    FROM listing l
    LEFT JOIN sale s ON s.listing_id = l.listing_id
    ORDER BY l.property_id, l.list_date DESC
)
SELECT p.property_id, p.street, p.city, p.bedrooms, p.has_pool, latest.price,
       p.image                      AS image_oid,
       octet_length(lo_get(p.image)) AS image_bytes
FROM latest
JOIN property p ON p.property_id = latest.property_id
WHERE latest.price = (SELECT MAX(price) FROM latest);

-- Export the picture to a file you can open (first house if there is a tie).
WITH latest AS (
    SELECT DISTINCT ON (l.property_id)
           l.property_id, COALESCE(s.sale_price, l.list_price) AS price
    FROM listing l
    LEFT JOIN sale s ON s.listing_id = l.listing_id
    ORDER BY l.property_id, l.list_date DESC
)
SELECT p.image AS top_image_oid
FROM latest
JOIN property p ON p.property_id = latest.property_id
ORDER BY latest.price DESC, p.property_id
LIMIT 1 \gset
\lo_export :top_image_oid 'output/most_expensive_house.png'

-- @query f
-- @english Record the sale of a property that was listed as available: listing 8 (3 Fieldstone Ct, Bethlehem, asking $239,000) sells to buyer 5 for $236,500 on 2005-04-02. The selling agent is the listing agent, and agent 6 represented the buyer. One transaction inserts the sale and marks the listing sold. The INSERT only fires while the listing is still active or pending, so it cannot sell a house twice.
BEGIN;

INSERT INTO sale (listing_id, buyer_id, selling_agent_id, buyer_agent_id, sale_price, sale_date)
SELECT l.listing_id, 5, l.agent_id, 6, 236500, DATE '2005-04-02'
FROM listing l
WHERE l.listing_id = 8
  AND l.status IN ('active', 'pending');

UPDATE listing
SET status = 'sold'
WHERE listing_id = 8
  AND EXISTS (SELECT 1 FROM sale WHERE listing_id = 8);

COMMIT;

SELECT s.sale_id, p.street, p.city, l.list_price, s.sale_price, s.sale_date,
       b.first_name || ' ' || b.last_name    AS buyer,
       sa.first_name || ' ' || sa.last_name  AS selling_agent,
       ba.first_name || ' ' || ba.last_name  AS buyers_agent,
       l.status
FROM sale s
JOIN listing  l  ON l.listing_id  = s.listing_id
JOIN property p  ON p.property_id = l.property_id
JOIN buyer    b  ON b.buyer_id    = s.buyer_id
JOIN agent    sa ON sa.agent_id   = s.selling_agent_id
LEFT JOIN agent ba ON ba.agent_id = s.buyer_agent_id
WHERE s.listing_id = 8;

-- @query g
-- @english Add a new agent to the database.
INSERT INTO agent (first_name, last_name, phone, email, hire_date)
VALUES ('Jordan', 'Ellison', '610-555-2011', 'jordan.ellison@lvhomes.example.com', DATE '2005-04-01')
ON CONFLICT (email) DO NOTHING;

SELECT * FROM agent WHERE email = 'jordan.ellison@lvhomes.example.com';

-- ---------------------------------------------------------------------
-- Additional queries
-- ---------------------------------------------------------------------

-- @query x1
-- @english Market snapshot: for each school district, how many homes are for sale right now, and the lowest, average and highest asking prices.
SELECT p.school_district,
       COUNT(*)                     AS homes_for_sale,
       MIN(l.list_price)            AS lowest,
       ROUND(AVG(l.list_price), 0)  AS average,
       MAX(l.list_price)            AS highest
FROM listing l
JOIN property p ON p.property_id = l.property_id
WHERE l.status = 'active'
GROUP BY p.school_district
ORDER BY homes_for_sale DESC, p.school_district;

-- @query x2
-- @english For each agent, show how many 2004 sales they worked on as the selling agent and how many as the buyer's agent, and the total dollar volume they were involved in. This uses both agent-to-sale relationships.
SELECT a.first_name || ' ' || a.last_name AS agent,
       COUNT(*) FILTER (WHERE s.selling_agent_id = a.agent_id) AS as_selling_agent,
       COUNT(*) FILTER (WHERE s.buyer_agent_id   = a.agent_id) AS as_buyers_agent,
       COALESCE(SUM(s.sale_price), 0)                          AS total_volume
FROM agent a
LEFT JOIN sale s
       ON (s.selling_agent_id = a.agent_id OR s.buyer_agent_id = a.agent_id)
      AND s.sale_date >= DATE '2004-01-01' AND s.sale_date < DATE '2005-01-01'
GROUP BY a.agent_id, a.first_name, a.last_name
ORDER BY total_volume DESC;

-- @query x3
-- @english Relisted homes: properties that went on the market more than once, with the earlier listing's outcome and how the asking price changed.
SELECT p.street, p.city,
       l1.list_date  AS first_listed, l1.list_price AS first_price, l1.status AS first_outcome,
       l2.list_date  AS relisted,     l2.list_price AS new_price,   l2.status AS current_status,
       l2.list_price - l1.list_price  AS price_change
FROM listing l1
JOIN listing l2  ON l2.property_id = l1.property_id AND l2.list_date > l1.list_date
JOIN property p  ON p.property_id  = l1.property_id
ORDER BY price_change, p.city;

-- @query x4
-- @english For 2004 sales in each city: number of sales, average sale-to-list price ratio (how close buyers paid to the asking price), and average days on market.
SELECT p.city,
       COUNT(*)                                        AS sales_2004,
       ROUND(AVG(s.sale_price / l.list_price) * 100, 1) AS avg_pct_of_asking,
       ROUND(AVG(s.sale_date - l.list_date), 1)        AS avg_days_on_market
FROM sale s
JOIN listing  l ON l.listing_id  = s.listing_id
JOIN property p ON p.property_id = l.property_id
WHERE s.sale_date >= DATE '2004-01-01' AND s.sale_date < DATE '2005-01-01'
GROUP BY p.city
ORDER BY sales_2004 DESC, p.city;
