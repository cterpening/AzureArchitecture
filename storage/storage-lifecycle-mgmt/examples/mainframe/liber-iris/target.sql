CREATE TABLE dbo.IrisPilotAccounts (
    ACCOUNT_ID varchar(8) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    ACCOUNT_NAME nvarchar(12) COLLATE Latin1_General_100_BIN2 NOT NULL,
    CREDIT_AMOUNT decimal(9,2) NOT NULL
);
GO
-- Export these three columns as UTF-8 CSV with headers after the vendor load.
SELECT ACCOUNT_ID,ACCOUNT_NAME,CREDIT_AMOUNT FROM dbo.IrisPilotAccounts ORDER BY ACCOUNT_ID;
