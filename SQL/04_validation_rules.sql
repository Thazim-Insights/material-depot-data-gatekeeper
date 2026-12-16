USE material_depot_ops;

DROP TABLE IF EXISTS validation_rules;

CREATE TABLE validation_rules (
    rule_no INT,
    area VARCHAR(20),
    rule_name VARCHAR(60),
    what_it_checks VARCHAR(200),
    why_it_matters VARCHAR(200)
);

INSERT INTO validation_rules VALUES
(1,'Catalog','Duplicate SKU','Same sku_id appears on more than one catalog row','Two products share one ID, so orders cannot be traced to one product'),
(2,'Catalog','Live listing without image','Listing is Live but image_url is blank','Customers see a blank product page'),
(3,'Catalog','Zero or negative price','unit_price is 0 or below','Wrong amount at checkout'),
(4,'Catalog','Negative stock','stock_qty is below 0','Stock count cannot be negative, so inventory is wrong'),
(5,'Catalog','Tile box missing coverage','Tile sold by Box has no coverage in sqft','Buyer cannot work out how many boxes cover the room'),
(6,'Catalog','Missing size','size is blank','Buyer cannot tell what they are buying'),
(7,'Orders','Unit mismatch','Order unit of sale differs from the catalog unit','Wrong quantity ships, for example Piece vs Box'),
(8,'Orders','Price mismatch','Order price differs from the catalog price','Customer is charged a different price than listed'),
(9,'Orders','Oversold','Ordered qty is above the available stock','Order cannot be fulfilled'),
(10,'Orders','Negative stock snapshot','Stock number on the order is below 0','The stock data itself is bad'),
(11,'Orders','Warehouse sync not done','Sync status is Failed, Pending or missing','Order never reached the warehouse');
