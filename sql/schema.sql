-- =====================================================================
-- CSE 241 Real-Estate Database -- Group 2
-- schema.sql : tables, keys, constraints, trigger, indexes
--
-- Matches docs/Group2_Project_ER_Diagram_and_Schema.pdf:
--   agent  (agent_id, first_name, last_name, phone, email, hire_date)
--   buyer  (buyer_id, first_name, last_name, phone, email)
--   seller (seller_id, first_name, last_name, phone, email)
--   property (property_id, street, city, state, zip, school_district,
--             bedrooms, bathrooms, sq_ft, year_built, has_pool, image)
--   listing (listing_id, property_id*, seller_id*, agent_id*,
--            list_price, list_date, status)
--   sale    (sale_id, listing_id*, buyer_id*, selling_agent_id*,
--            buyer_agent_id*, sale_price, sale_date)
-- ("school district" in the PDF is written school_district here.)
-- =====================================================================

DROP TABLE IF EXISTS sale     CASCADE;
DROP TABLE IF EXISTS listing  CASCADE;
DROP TABLE IF EXISTS property CASCADE;
DROP TABLE IF EXISTS seller   CASCADE;
DROP TABLE IF EXISTS buyer    CASCADE;
DROP TABLE IF EXISTS agent    CASCADE;
DROP FUNCTION IF EXISTS check_sale_date() CASCADE;

-- ---------------------------------------------------------------------
-- People
-- ---------------------------------------------------------------------
CREATE TABLE agent (
    agent_id    SERIAL       PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    phone       VARCHAR(20),
    email       VARCHAR(100) NOT NULL UNIQUE,
    hire_date   DATE         NOT NULL
);

CREATE TABLE buyer (
    buyer_id    SERIAL       PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    phone       VARCHAR(20),
    email       VARCHAR(100)
);

CREATE TABLE seller (
    seller_id   SERIAL       PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    phone       VARCHAR(20),
    email       VARCHAR(100)
);

-- ---------------------------------------------------------------------
-- Property: the physical house. image is a large-object OID (lo_import),
-- NULL for most houses.
-- ---------------------------------------------------------------------
CREATE TABLE property (
    property_id     SERIAL        PRIMARY KEY,
    street          VARCHAR(100)  NOT NULL,
    city            VARCHAR(50)   NOT NULL,
    state           CHAR(2)       NOT NULL DEFAULT 'PA',
    zip             VARCHAR(10)   NOT NULL,
    school_district VARCHAR(50)   NOT NULL,
    bedrooms        INTEGER       NOT NULL CHECK (bedrooms >= 0),
    bathrooms       NUMERIC(3,1)  NOT NULL CHECK (bathrooms >= 0),
    sq_ft           INTEGER       CHECK (sq_ft > 0),
    year_built      INTEGER       CHECK (year_built BETWEEN 1700 AND 2100),
    has_pool        BOOLEAN       NOT NULL DEFAULT FALSE,
    image           OID,
    UNIQUE (street, city, zip)
);

-- ---------------------------------------------------------------------
-- Listing: one time a property was put on the market.
--   Seller   1 -> N Listing
--   Property 1 -> N Listing  (relisting after a failed sale)
--   Agent    1 -> N Listing  (listing agent)
-- ---------------------------------------------------------------------
CREATE TABLE listing (
    listing_id   SERIAL         PRIMARY KEY,
    property_id  INTEGER        NOT NULL REFERENCES property(property_id),
    seller_id    INTEGER        NOT NULL REFERENCES seller(seller_id),
    agent_id     INTEGER        NOT NULL REFERENCES agent(agent_id),
    list_price   NUMERIC(12,2)  NOT NULL CHECK (list_price > 0),
    list_date    DATE           NOT NULL,
    status       VARCHAR(10)    NOT NULL DEFAULT 'active'
                 CHECK (status IN ('active', 'pending', 'sold', 'withdrawn', 'expired'))
);

-- ---------------------------------------------------------------------
-- Sale: a listing closes in at most one sale (UNIQUE listing_id).
--   Buyer 1 -> N Sale
--   Agent 1 -> N Sale as selling agent (required)
--   Agent 1 -> N Sale as buyer's agent (optional, NULL = none)
-- ---------------------------------------------------------------------
CREATE TABLE sale (
    sale_id           SERIAL         PRIMARY KEY,
    listing_id        INTEGER        NOT NULL UNIQUE REFERENCES listing(listing_id),
    buyer_id          INTEGER        NOT NULL REFERENCES buyer(buyer_id),
    selling_agent_id  INTEGER        NOT NULL REFERENCES agent(agent_id),
    buyer_agent_id    INTEGER                 REFERENCES agent(agent_id),
    sale_price        NUMERIC(12,2)  NOT NULL CHECK (sale_price > 0),
    sale_date         DATE           NOT NULL
);

-- ---------------------------------------------------------------------
-- Integrity rule that spans two tables: a sale cannot close before its
-- listing went on the market (sale_date >= listing.list_date).
-- ---------------------------------------------------------------------
CREATE FUNCTION check_sale_date() RETURNS trigger AS $$
DECLARE
    v_list_date DATE;
BEGIN
    SELECT list_date INTO v_list_date
    FROM listing
    WHERE listing_id = NEW.listing_id;

    IF v_list_date IS NOT NULL AND NEW.sale_date < v_list_date THEN
        RAISE EXCEPTION 'sale_date % is before list_date % for listing %',
            NEW.sale_date, v_list_date, NEW.listing_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_sale_date
    BEFORE INSERT OR UPDATE OF sale_date, listing_id ON sale
    FOR EACH ROW EXECUTE FUNCTION check_sale_date();

-- ---------------------------------------------------------------------
-- Indexes: search columns plus every foreign-key column.
-- (sale.listing_id is already indexed by its UNIQUE constraint.)
-- ---------------------------------------------------------------------
CREATE INDEX idx_property_city            ON property (city);
CREATE INDEX idx_property_school_district ON property (school_district);
CREATE INDEX idx_listing_status           ON listing  (status);
CREATE INDEX idx_listing_property_id      ON listing  (property_id);
CREATE INDEX idx_listing_seller_id        ON listing  (seller_id);
CREATE INDEX idx_listing_agent_id         ON listing  (agent_id);
CREATE INDEX idx_sale_sale_date           ON sale     (sale_date);
CREATE INDEX idx_sale_buyer_id            ON sale     (buyer_id);
CREATE INDEX idx_sale_selling_agent_id    ON sale     (selling_agent_id);
CREATE INDEX idx_sale_buyer_agent_id      ON sale     (buyer_agent_id);
