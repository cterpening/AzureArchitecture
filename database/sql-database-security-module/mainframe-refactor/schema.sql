CREATE TABLE dbo.RefactorCustomer (
    account_id char(6) PRIMARY KEY,
    tier char(1) NOT NULL CHECK (tier IN ('W','R'))
);
CREATE TABLE dbo.RefactorPrice (
    tx_id char(8) PRIMARY KEY,
    account_id char(6) NOT NULL,
    gross_cents int NOT NULL,
    freight_cents int NOT NULL,
    source_hash char(64) NOT NULL,
    status varchar(8) NOT NULL CHECK (status IN ('POSTED','UNKNOWN','FREIGHT')),
    discount_cents int NOT NULL,
    net_cents int NOT NULL
);
