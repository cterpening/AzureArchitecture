CREATE TABLE dbo.CommerceOrder (
    order_id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    request_hash CHAR(64) NOT NULL,
    currency CHAR(3) NOT NULL,
    total_cents BIGINT NOT NULL CHECK (total_cents >= 0)
);
CREATE TABLE dbo.CommerceOrderLine (
    order_id UNIQUEIDENTIFIER NOT NULL REFERENCES dbo.CommerceOrder(order_id),
    sku VARCHAR(40) NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_cents BIGINT NOT NULL CHECK (unit_cents >= 0),
    catalog_revision VARCHAR(80) NOT NULL,
    PRIMARY KEY (order_id, sku)
);
