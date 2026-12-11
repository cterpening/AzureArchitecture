IF OBJECT_ID('dbo.BatchAccount','U') IS NULL
CREATE TABLE dbo.BatchAccount (account_id VARCHAR(32) PRIMARY KEY, cents BIGINT NOT NULL CHECK (cents >= 0));
GO
IF OBJECT_ID('dbo.BatchReceipt','U') IS NULL
CREATE TABLE dbo.BatchReceipt (tx_id CHAR(36) PRIMARY KEY, debit VARCHAR(32) NOT NULL, credit VARCHAR(32) NOT NULL,
    cents BIGINT NOT NULL CHECK (cents > 0));
GO
