-- Run in an isolated catalog and existing schema owned by the test operator.
-- CREATE TABLE fails if the proposed training data already exists.
CREATE TABLE demo.logistics.shipments USING DELTA AS
SELECT concat('S-', lpad(cast(id AS STRING), 4, '0')) AS shipment_id,
       CASE WHEN id % 4 = 0 THEN 'holdout' ELSE 'train' END AS split,
       cast(id AS DOUBLE) AS distance_km,
       cast(id % 5 + 1 AS DOUBLE) AS units,
       cast(7 + 3 * id + 4 * (id % 5 + 1) AS DOUBLE) AS minutes
FROM range(1, 41);
DESCRIBE HISTORY demo.logistics.shipments;
