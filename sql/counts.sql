-- counts.sql : SELECT COUNT(*) for each relation in the schema.
SELECT 'agent'    AS relation, COUNT(*) AS row_count FROM agent
UNION ALL SELECT 'buyer',    COUNT(*) FROM buyer
UNION ALL SELECT 'seller',   COUNT(*) FROM seller
UNION ALL SELECT 'property', COUNT(*) FROM property
UNION ALL SELECT 'listing',  COUNT(*) FROM listing
UNION ALL SELECT 'sale',     COUNT(*) FROM sale
UNION ALL SELECT 'property images (large objects)', COUNT(*) FROM property WHERE image IS NOT NULL;
