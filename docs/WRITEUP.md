# CSE 241 Real-Estate Database: Group 2

**Members:** Sabrina Beshir, Raif Njie, Bezalel Lemma  
**DBMS:** PostgreSQL 15.13 (Homebrew) on aarch64-apple-darwin24.4.0  
**Database:** `realestate_g2`  
**Generated:** 2026-12-05 by `scripts/make_writeup.py` (every answer below is real output from this run)

## Contents

1. E-R diagram: see `docs/Group2_Project_ER_Diagram_and_Schema.pdf`
2. Relational schema (`\d` output)
3. Integrity tests
4. Table sizes (`SELECT COUNT(*)`)
5. Queries (a) to (g) and extra queries: English, SQL, answer

## 1. E-R diagram

The ERD and cardinalities are in `docs/Group2_Project_ER_Diagram_and_Schema.pdf`. The implemented schema matches it exactly. The only change is that the attribute written "school district" is named `school_district`.

## 2. Relational schema

Created by `sql/schema.sql`. Beyond the keys and NOT NULL columns:

- `sale.listing_id` is `UNIQUE`: a listing ends in at most one sale (Listing to Sale is 1 to 0..1).
- `agent.email` is `UNIQUE`, and so is the address `(street, city, zip)` on `property`.
- `sale.buyer_agent_id` is nullable: a buyer's agent is optional. `sale.selling_agent_id` is required.
- CHECK constraints: `listing.status IN ('active','pending','sold','withdrawn','expired')`, `list_price > 0`, `sale_price > 0`, `bedrooms >= 0`, `bathrooms >= 0`, `sq_ft > 0`, `year_built BETWEEN 1700 AND 2100`.
- Trigger `trg_sale_date` (function `check_sale_date`) rejects any sale whose `sale_date` is earlier than its listing's `list_date`. A CHECK cannot do this because it spans two tables.
- Indexes on `property.city`, `property.school_district`, `listing.status`, `sale.sale_date` and on every foreign-key column.
- `property.image` is an `OID` that references a PostgreSQL large object loaded with `\lo_import`.

```
                                         Table "public.agent"
   Column   |          Type          | Collation | Nullable |                 Default                 
------------+------------------------+-----------+----------+-----------------------------------------
 agent_id   | integer                |           | not null | nextval('agent_agent_id_seq'::regclass)
 first_name | character varying(50)  |           | not null | 
 last_name  | character varying(50)  |           | not null | 
 phone      | character varying(20)  |           |          | 
 email      | character varying(100) |           | not null | 
 hire_date  | date                   |           | not null | 
Indexes:
    "agent_pkey" PRIMARY KEY, btree (agent_id)
    "agent_email_key" UNIQUE CONSTRAINT, btree (email)
Referenced by:
    TABLE "listing" CONSTRAINT "listing_agent_id_fkey" FOREIGN KEY (agent_id) REFERENCES agent(agent_id)
    TABLE "sale" CONSTRAINT "sale_buyer_agent_id_fkey" FOREIGN KEY (buyer_agent_id) REFERENCES agent(agent_id)
    TABLE "sale" CONSTRAINT "sale_selling_agent_id_fkey" FOREIGN KEY (selling_agent_id) REFERENCES agent(agent_id)

                                         Table "public.buyer"
   Column   |          Type          | Collation | Nullable |                 Default                 
------------+------------------------+-----------+----------+-----------------------------------------
 buyer_id   | integer                |           | not null | nextval('buyer_buyer_id_seq'::regclass)
 first_name | character varying(50)  |           | not null | 
 last_name  | character varying(50)  |           | not null | 
 phone      | character varying(20)  |           |          | 
 email      | character varying(100) |           |          | 
Indexes:
    "buyer_pkey" PRIMARY KEY, btree (buyer_id)
Referenced by:
    TABLE "sale" CONSTRAINT "sale_buyer_id_fkey" FOREIGN KEY (buyer_id) REFERENCES buyer(buyer_id)

                                         Table "public.seller"
   Column   |          Type          | Collation | Nullable |                  Default                  
------------+------------------------+-----------+----------+-------------------------------------------
 seller_id  | integer                |           | not null | nextval('seller_seller_id_seq'::regclass)
 first_name | character varying(50)  |           | not null | 
 last_name  | character varying(50)  |           | not null | 
 phone      | character varying(20)  |           |          | 
 email      | character varying(100) |           |          | 
Indexes:
    "seller_pkey" PRIMARY KEY, btree (seller_id)
Referenced by:
    TABLE "listing" CONSTRAINT "listing_seller_id_fkey" FOREIGN KEY (seller_id) REFERENCES seller(seller_id)

                                             Table "public.property"
     Column      |          Type          | Collation | Nullable |                    Default                    
-----------------+------------------------+-----------+----------+-----------------------------------------------
 property_id     | integer                |           | not null | nextval('property_property_id_seq'::regclass)
 street          | character varying(100) |           | not null | 
 city            | character varying(50)  |           | not null | 
 state           | character(2)           |           | not null | 'PA'::bpchar
 zip             | character varying(10)  |           | not null | 
 school_district | character varying(50)  |           | not null | 
 bedrooms        | integer                |           | not null | 
 bathrooms       | numeric(3,1)           |           | not null | 
 sq_ft           | integer                |           |          | 
 year_built      | integer                |           |          | 
 has_pool        | boolean                |           | not null | false
 image           | oid                    |           |          | 
Indexes:
    "property_pkey" PRIMARY KEY, btree (property_id)
    "idx_property_city" btree (city)
    "idx_property_school_district" btree (school_district)
    "property_street_city_zip_key" UNIQUE CONSTRAINT, btree (street, city, zip)
Check constraints:
    "property_bathrooms_check" CHECK (bathrooms >= 0::numeric)
    "property_bedrooms_check" CHECK (bedrooms >= 0)
    "property_sq_ft_check" CHECK (sq_ft > 0)
    "property_year_built_check" CHECK (year_built >= 1700 AND year_built <= 2100)
Referenced by:
    TABLE "listing" CONSTRAINT "listing_property_id_fkey" FOREIGN KEY (property_id) REFERENCES property(property_id)

                                          Table "public.listing"
   Column    |         Type          | Collation | Nullable |                   Default                   
-------------+-----------------------+-----------+----------+---------------------------------------------
 listing_id  | integer               |           | not null | nextval('listing_listing_id_seq'::regclass)
 property_id | integer               |           | not null | 
 seller_id   | integer               |           | not null | 
 agent_id    | integer               |           | not null | 
 list_price  | numeric(12,2)         |           | not null | 
 list_date   | date                  |           | not null | 
 status      | character varying(10) |           | not null | 'active'::character varying
Indexes:
    "listing_pkey" PRIMARY KEY, btree (listing_id)
    "idx_listing_agent_id" btree (agent_id)
    "idx_listing_property_id" btree (property_id)
    "idx_listing_seller_id" btree (seller_id)
    "idx_listing_status" btree (status)
Check constraints:
    "listing_list_price_check" CHECK (list_price > 0::numeric)
    "listing_status_check" CHECK (status::text = ANY (ARRAY['active'::character varying, 'pending'::character varying, 'sold'::character varying, 'withdrawn'::character varying, 'expired'::character varying]::text[]))
Foreign-key constraints:
    "listing_agent_id_fkey" FOREIGN KEY (agent_id) REFERENCES agent(agent_id)
    "listing_property_id_fkey" FOREIGN KEY (property_id) REFERENCES property(property_id)
    "listing_seller_id_fkey" FOREIGN KEY (seller_id) REFERENCES seller(seller_id)
Referenced by:
    TABLE "sale" CONSTRAINT "sale_listing_id_fkey" FOREIGN KEY (listing_id) REFERENCES listing(listing_id)

                                       Table "public.sale"
      Column      |     Type      | Collation | Nullable |                Default                
------------------+---------------+-----------+----------+---------------------------------------
 sale_id          | integer       |           | not null | nextval('sale_sale_id_seq'::regclass)
 listing_id       | integer       |           | not null | 
 buyer_id         | integer       |           | not null | 
 selling_agent_id | integer       |           | not null | 
 buyer_agent_id   | integer       |           |          | 
 sale_price       | numeric(12,2) |           | not null | 
 sale_date        | date          |           | not null | 
Indexes:
    "sale_pkey" PRIMARY KEY, btree (sale_id)
    "idx_sale_buyer_agent_id" btree (buyer_agent_id)
    "idx_sale_buyer_id" btree (buyer_id)
    "idx_sale_sale_date" btree (sale_date)
    "idx_sale_selling_agent_id" btree (selling_agent_id)
    "sale_listing_id_key" UNIQUE CONSTRAINT, btree (listing_id)
Check constraints:
    "sale_sale_price_check" CHECK (sale_price > 0::numeric)
Foreign-key constraints:
    "sale_buyer_agent_id_fkey" FOREIGN KEY (buyer_agent_id) REFERENCES agent(agent_id)
    "sale_buyer_id_fkey" FOREIGN KEY (buyer_id) REFERENCES buyer(buyer_id)
    "sale_listing_id_fkey" FOREIGN KEY (listing_id) REFERENCES listing(listing_id)
    "sale_selling_agent_id_fkey" FOREIGN KEY (selling_agent_id) REFERENCES agent(agent_id)
Triggers:
    trg_sale_date BEFORE INSERT OR UPDATE OF sale_date, listing_id ON sale FOR EACH ROW EXECUTE FUNCTION check_sale_date()

                            List of functions
 Schema |      Name       | Result data type | Argument data types | Type 
--------+-----------------+------------------+---------------------+------
 public | check_sale_date | trigger          |                     | func
(1 row)
```

## 3. Integrity tests

`sql/tests.sql` tries invalid changes inside a transaction that is rolled back. Each one must fail with the expected error:

```
PASS: sale_date before list_date -> sale_date 2004-12-01 is before list_date 2005-01-10 for listing 8
PASS: update sale_date to before list_date -> sale_date 1999-01-01 is before list_date 2003-11-25 for listing 16
PASS: second sale for the same listing -> duplicate key value violates unique constraint "sale_listing_id_key"
PASS: negative list price -> new row for relation "listing" violates check constraint "listing_list_price_check"
PASS: zero sale price -> new row for relation "sale" violates check constraint "sale_sale_price_check"
PASS: invalid listing status -> new row for relation "listing" violates check constraint "listing_status_check"
PASS: sale with unknown buyer -> insert or update on table "sale" violates foreign key constraint "sale_buyer_id_fkey"
PASS: listing with unknown agent -> insert or update on table "listing" violates foreign key constraint "listing_agent_id_fkey"
PASS: delete an agent who has listings -> update or delete on table "agent" violates foreign key constraint "listing_agent_id_fkey" on table "listing"
PASS: sale without a selling agent -> null value in column "selling_agent_id" of relation "sale" violates not-null constraint
PASS: sale with no buyer's agent (NULL buyer_agent_id) accepted
```

## 4. Table sizes

After loading the synthetic data (`sql/counts.sql`):

```
            relation             | row_count 
---------------------------------+-----------
 agent                           |        10
 buyer                           |        75
 seller                          |        80
 property                        |       125
 listing                         |       145
 sale                            |        67
 property images (large objects) |         3
(7 rows)
```

At the end of this run, after query (f) recorded one sale and query (g) added one agent:

```
            relation             | row_count 
---------------------------------+-----------
 agent                           |        11
 buyer                           |        75
 seller                          |        80
 property                        |       125
 listing                         |       145
 sale                            |        68
 property images (large objects) |         3
(7 rows)
```

## 5. Queries

Each listing has a `status`. "For sale" means `status = 'active'`. Days on market is `sale_date - list_date` for the listing that sold.

### (a)

**Query in English:** Find the addresses of homes for sale in the city "Bethlehem" with an asking price between $200,000 and $250,000.

**SQL:**

```sql
SELECT p.street, p.city, p.state, p.zip, l.list_price
FROM property p
JOIN listing  l ON l.property_id = p.property_id
WHERE p.city = 'Bethlehem'
  AND l.status = 'active'
  AND l.list_price BETWEEN 200000 AND 250000
ORDER BY l.list_price;
```

**Answer:**

```
      street       |   city    | state |  zip  | list_price 
-------------------+-----------+-------+-------+------------
 2234 Brook Pl     | Bethlehem | PA    | 18017 |  204900.00
 232 Highland Pl   | Bethlehem | PA    | 18015 |  206600.00
 4351 Summit Dr    | Bethlehem | PA    | 18018 |  212200.00
 523 Hawthorne Ave | Bethlehem | PA    | 18017 |  219500.00
 3906 Oak Ct       | Bethlehem | PA    | 18018 |  232000.00
 3 Fieldstone Ct   | Bethlehem | PA    | 18017 |  239000.00
 3501 Hickory Blvd | Bethlehem | PA    | 18017 |  246900.00
 4112 Church Cir   | Bethlehem | PA    | 18017 |  249900.00
(8 rows)
```

### (b)

**Query in English:** Find the addresses of homes for sale in the "Parkland" school district with 4 or more bedrooms and no swimming pool.

**SQL:**

```sql
SELECT p.street, p.city, p.state, p.zip, p.bedrooms, p.has_pool, l.list_price
FROM property p
JOIN listing  l ON l.property_id = p.property_id
WHERE p.school_district = 'Parkland'
  AND p.bedrooms >= 4
  AND p.has_pool = FALSE
  AND l.status = 'active'
ORDER BY l.list_price;
```

**Answer:**

```
      street       |     city      | state |  zip  | bedrooms | has_pool | list_price 
-------------------+---------------+-------+-------+----------+----------+------------
 4251 Jefferson Rd | Orefield      | PA    | 18069 |        4 | f        |  267700.00
 4856 Poplar Pl    | Schnecksville | PA    | 18078 |        4 | f        |  291000.00
 3373 Ridge Dr     | Orefield      | PA    | 18069 |        5 | f        |  315900.00
 964 Maple Cir     | Allentown     | PA    | 18104 |        4 | f        |  320800.00
 555 Juniper Ave   | Allentown     | PA    | 18104 |        4 | f        |  336900.00
 4894 Jefferson Dr | Schnecksville | PA    | 18078 |        4 | f        |  339500.00
 4817 Juniper St   | Orefield      | PA    | 18069 |        5 | f        |  347100.00
 2046 Cedar Ln     | Schnecksville | PA    | 18078 |        4 | f        |  358500.00
 4776 Walnut Pl    | Allentown     | PA    | 18104 |        5 | f        |  377200.00
(9 rows)
```

### (c)

**Query in English:** Find the name of the agent who sold the most property in 2004, measured by total dollar value of sales (ties would all be listed).

**SQL:**

```sql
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
```

**Answer:**

```
 first_name | last_name | homes_sold | total_sales 
------------+-----------+------------+-------------
 Derek      | Fong      |          9 |  1941000.00
(1 row)
```

### (d)

**Query in English:** For each agent, compute the average selling price of the properties they sold in 2004 and the average number of days those properties were on the market (sale date minus the listing date). Agents with no 2004 sales are shown with empty averages.

**SQL:**

```sql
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
```

**Answer:**

```
 agent_id |     agent      | sold_2004 | avg_sale_price | avg_days_on_market 
----------+----------------+-----------+----------------+--------------------
        9 | Olivia Strand  |         3 |      274666.67 |              107.7
        6 | Samuel Osei    |         5 |      271300.00 |               44.4
        8 | Victor Reyes   |         4 |      257625.00 |               74.8
        1 | Grace Holloway |         8 |      235937.50 |               67.3
        2 | Marcus Bennett |         6 |      233083.33 |               65.3
        3 | Elena Vasquez  |         6 |      216083.33 |               57.8
        4 | Derek Fong     |         9 |      215666.67 |               93.8
        7 | Natalie Brooks |         9 |      212888.89 |               76.9
        5 | Hannah Kessler |         3 |      173000.00 |               64.3
       10 | Isaac Moreau   |         0 |                |                   
(10 rows)
```

### (e)

**Query in English:** Show a picture of the most expensive house(s) in the database. A house's price is its sale price if its latest listing sold, otherwise its latest asking price. The image is a large object; psql's \lo_export writes it to output/most_expensive_house.png.

**SQL:**

```sql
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
```

**Answer:**

```
 property_id |      street       |    city    | bedrooms | has_pool |   price    | image_oid | image_bytes 
-------------+-------------------+------------+----------+----------+------------+-----------+-------------
           1 | 1 Saucon Ridge Rd | Hellertown |        6 | t        | 1250000.00 |     33431 |        1028
(1 row)

lo_export
```

Exported picture (`output/most_expensive_house.png`, a placeholder image, not a real house):

![Most expensive house](../output/most_expensive_house.png)

### (f)

**Query in English:** Record the sale of a property that was listed as available: listing 8 (3 Fieldstone Ct, Bethlehem, asking $239,000) sells to buyer 5 for $236,500 on 2005-04-02. The selling agent is the listing agent, and agent 6 represented the buyer. One transaction inserts the sale and marks the listing sold. The INSERT only fires while the listing is still active or pending, so it cannot sell a house twice.

**SQL:**

```sql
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
```

**Answer:**

```
BEGIN
INSERT 0 1
UPDATE 1
COMMIT
 sale_id |     street      |   city    | list_price | sale_price | sale_date  |     buyer      | selling_agent | buyers_agent | status 
---------+-----------------+-----------+------------+------------+------------+----------------+---------------+--------------+--------
      68 | 3 Fieldstone Ct | Bethlehem |  239000.00 |  236500.00 | 2005-04-02 | Andrew Roberts | Elena Vasquez | Samuel Osei  | sold
(1 row)
```

### (g)

**Query in English:** Add a new agent to the database.

**SQL:**

```sql
INSERT INTO agent (first_name, last_name, phone, email, hire_date)
VALUES ('Jordan', 'Ellison', '610-555-2011', 'jordan.ellison@lvhomes.example.com', DATE '2005-04-01')
ON CONFLICT (email) DO NOTHING;

SELECT * FROM agent WHERE email = 'jordan.ellison@lvhomes.example.com';
```

**Answer:**

```
INSERT 0 1
 agent_id | first_name | last_name |    phone     |               email                | hire_date  
----------+------------+-----------+--------------+------------------------------------+------------
       11 | Jordan     | Ellison   | 610-555-2011 | jordan.ellison@lvhomes.example.com | 2005-04-01
(1 row)
```

### Extra query 1

**Query in English:** Market snapshot: for each school district, how many homes are for sale right now, and the lowest, average and highest asking prices.

**SQL:**

```sql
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
```

**Answer:**

```
 school_district  | homes_for_sale |  lowest   | average |  highest   
------------------+----------------+-----------+---------+------------
 Bethlehem Area   |             14 | 177300.00 |  225186 |  296800.00
 Parkland         |             12 | 188900.00 |  321867 |  377200.00
 Easton Area      |              4 | 160900.00 |  208975 |  241800.00
 Nazareth Area    |              4 | 181400.00 |  210950 |  223400.00
 Saucon Valley    |              4 | 253300.00 |  535650 | 1250000.00
 East Penn        |              3 | 231000.00 |  254433 |  281900.00
 Allentown        |              2 | 125100.00 |  150650 |  176200.00
 Whitehall-Coplay |              1 | 268000.00 |  268000 |  268000.00
(8 rows)
```

### Extra query 2

**Query in English:** For each agent, show how many 2004 sales they worked on as the selling agent and how many as the buyer's agent, and the total dollar volume they were involved in. This uses both agent-to-sale relationships.

**SQL:**

```sql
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
```

**Answer:**

```
     agent      | as_selling_agent | as_buyers_agent | total_volume 
----------------+------------------+-----------------+--------------
 Grace Holloway |                8 |               3 |   2600000.00
 Samuel Osei    |                5 |               5 |   2514500.00
 Marcus Bennett |                6 |               4 |   2439000.00
 Natalie Brooks |                9 |               2 |   2406000.00
 Derek Fong     |                9 |               1 |   2246000.00
 Elena Vasquez  |                6 |               3 |   1923000.00
 Olivia Strand  |                3 |               5 |   1878500.00
 Hannah Kessler |                3 |               5 |   1685500.00
 Victor Reyes   |                4 |               2 |   1492500.00
 Isaac Moreau   |                0 |               4 |    715000.00
 Jordan Ellison |                0 |               0 |            0
(11 rows)
```

### Extra query 3

**Query in English:** Relisted homes: properties that went on the market more than once, with the earlier listing's outcome and how the asking price changed.

**SQL:**

```sql
SELECT p.street, p.city,
       l1.list_date  AS first_listed, l1.list_price AS first_price, l1.status AS first_outcome,
       l2.list_date  AS relisted,     l2.list_price AS new_price,   l2.status AS current_status,
       l2.list_price - l1.list_price  AS price_change
FROM listing l1
JOIN listing l2  ON l2.property_id = l1.property_id AND l2.list_date > l1.list_date
JOIN property p  ON p.property_id  = l1.property_id
ORDER BY price_change, p.city;
```

**Answer:**

```
       street       |    city    | first_listed | first_price | first_outcome |  relisted  | new_price | current_status | price_change 
--------------------+------------+--------------+-------------+---------------+------------+-----------+----------------+--------------
 3073 Brook Ct      | Orefield   | 2004-03-28   |   362200.00 | withdrawn     | 2004-09-29 | 335300.00 | sold           |    -26900.00
 976 Summit Ave     | Hellertown | 2004-02-23   |   305800.00 | withdrawn     | 2004-10-02 | 283100.00 | active         |    -22700.00
 3954 Oak Pl        | Orefield   | 2003-10-31   |   304400.00 | expired       | 2004-08-18 | 281800.00 | withdrawn      |    -22600.00
 4224 Poplar Blvd   | Hellertown | 2003-04-25   |   297000.00 | withdrawn     | 2004-04-21 | 275000.00 | sold           |    -22000.00
 3168 Summit Cir    | Easton     | 2003-10-15   |   292700.00 | withdrawn     | 2004-05-01 | 271000.00 | sold           |    -21700.00
 3287 Linden Way    | Orefield   | 2003-05-11   |   289700.00 | expired       | 2003-09-15 | 268200.00 | sold           |    -21500.00
 1821 Lakeview St   | Nazareth   | 2003-03-08   |   280400.00 | withdrawn     | 2004-03-10 | 259600.00 | sold           |    -20800.00
 2925 Cedar Ct      | Allentown  | 2003-04-11   |   276800.00 | withdrawn     | 2004-03-17 | 256300.00 | sold           |    -20500.00
 4907 Jefferson Way | Easton     | 2003-09-30   |   272000.00 | withdrawn     | 2004-07-15 | 251900.00 | sold           |    -20100.00
 3436 Franklin Blvd | Easton     | 2003-06-04   |   261000.00 | expired       | 2004-09-25 | 241700.00 | sold           |    -19300.00
 1539 Hickory Ave   | Whitehall  | 2003-10-21   |   260300.00 | expired       | 2004-08-13 | 241000.00 | sold           |    -19300.00
 2316 Mill Blvd     | Allentown  | 2003-04-06   |   245700.00 | expired       | 2004-02-22 | 227500.00 | sold           |    -18200.00
 3881 Walnut Cir    | Macungie   | 2003-12-14   |   244100.00 | expired       | 2005-02-06 | 226000.00 | pending        |    -18100.00
 4139 Meadow Way    | Allentown  | 2003-11-11   |   228500.00 | withdrawn     | 2004-05-21 | 211500.00 | sold           |    -17000.00
 4299 Highland Pl   | Hellertown | 2003-11-19   |   228700.00 | expired       | 2004-08-25 | 211800.00 | sold           |    -16900.00
 1036 Brook Blvd    | Whitehall  | 2003-03-06   |   197300.00 | withdrawn     | 2004-01-04 | 182700.00 | sold           |    -14600.00
 2640 Union Ct      | Bethlehem  | 2003-06-17   |   191500.00 | withdrawn     | 2005-03-12 | 177300.00 | active         |    -14200.00
 3415 Valley Ct     | Bethlehem  | 2003-08-21   |   185100.00 | withdrawn     | 2004-07-11 | 171400.00 | sold           |    -13700.00
 753 Poplar Blvd    | Allentown  | 2003-05-21   |   162400.00 | withdrawn     | 2003-10-01 | 150300.00 | sold           |    -12100.00
 2877 Franklin St   | Whitehall  | 2004-03-23   |   131900.00 | withdrawn     | 2004-10-04 | 122100.00 | sold           |     -9800.00
(20 rows)
```

### Extra query 4

**Query in English:** For 2004 sales in each city: number of sales, average sale-to-list price ratio (how close buyers paid to the asking price), and average days on market.

**SQL:**

```sql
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
```

**Answer:**

```
     city      | sales_2004 | avg_pct_of_asking | avg_days_on_market 
---------------+------------+-------------------+--------------------
 Allentown     |         16 |              97.0 |               74.4
 Bethlehem     |          8 |              97.0 |               86.9
 Orefield      |          6 |              96.6 |               79.0
 Whitehall     |          5 |              96.2 |               63.2
 Easton        |          4 |              96.9 |               53.3
 Hellertown    |          4 |              98.9 |               52.5
 Macungie      |          3 |              95.1 |               34.3
 Schnecksville |          3 |              98.2 |              103.3
 Emmaus        |          2 |              97.7 |               58.0
 Nazareth      |          2 |             100.2 |              111.5
(10 rows)
```
