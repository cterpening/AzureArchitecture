CREATE TABLE dbo.ZosPilotAccount (
    AccountKey char(64) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    Balance bigint NOT NULL CHECK (Balance BETWEEN 0 AND 9000000000000000)
);
CREATE TABLE dbo.ZosPilotReceipt (
    RequestKey char(64) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    DebitAccount char(64) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.ZosPilotAccount(AccountKey),
    CreditAccount char(64) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.ZosPilotAccount(AccountKey),
    Amount bigint NOT NULL,
    Decision varchar(9) NOT NULL,
    Terminal varchar(24) NOT NULL,
    DebitAfter bigint NOT NULL,
    CreditAfter bigint NOT NULL
);
GO
CREATE PROCEDURE dbo.ZosPilotTransfer
    @RequestKey char(64), @Debit char(64), @Credit char(64), @Amount bigint, @Decision varchar(9)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @Amount IS NULL OR @Amount NOT BETWEEN 1 AND 9000000000000000 OR @Debit = @Credit
       OR @Debit IS NULL OR @Credit IS NULL OR @Decision IS NULL OR @Decision NOT IN ('SYNCPOINT','BACKOUT')
       OR @RequestKey IS NULL
       THROW 50001, 'Invalid pilot transfer.', 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int;
        EXEC @lock = sp_getapplock @Resource=@RequestKey, @LockMode='Exclusive', @LockOwner='Transaction', @LockTimeout=15000;
        IF @lock < 0 THROW 50002, 'Cannot reserve pilot request ID.', 1;
        IF EXISTS (SELECT 1 FROM dbo.ZosPilotReceipt WHERE RequestKey=@RequestKey)
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.ZosPilotReceipt WHERE RequestKey=@RequestKey
                           AND DebitAccount=@Debit AND CreditAccount=@Credit AND Amount=@Amount AND Decision=@Decision)
                THROW 50003, 'Request ID has conflicting transfer content.', 1;
        END
        ELSE
        BEGIN
            -- Lock both accounts in a consistent order before reading business balances.
            DECLARE @first char(64) = IIF(@Debit < @Credit,@Debit,@Credit),
                    @second char(64) = IIF(@Debit < @Credit,@Credit,@Debit);
            DECLARE @firstBalance bigint, @secondBalance bigint;
            SELECT @firstBalance=Balance FROM dbo.ZosPilotAccount WITH (UPDLOCK,HOLDLOCK) WHERE AccountKey=@first;
            SELECT @secondBalance=Balance FROM dbo.ZosPilotAccount WITH (UPDLOCK,HOLDLOCK) WHERE AccountKey=@second;
            IF @firstBalance IS NULL OR @secondBalance IS NULL THROW 50004, 'Unknown account.', 1;
            DECLARE @src bigint = IIF(@first=@Debit,@firstBalance,@secondBalance),
                    @dst bigint = IIF(@first=@Credit,@firstBalance,@secondBalance), @terminal varchar(24);
            IF @src < @Amount
                SET @terminal='INSUFFICIENT FUNDS';
            ELSE
            BEGIN
                SAVE TRANSACTION TransferWork;
                UPDATE dbo.ZosPilotAccount SET Balance=Balance-@Amount WHERE AccountKey=@Debit;
                IF @Decision='BACKOUT'
                BEGIN
                    ROLLBACK TRANSACTION TransferWork;
                    SET @terminal='TRANSFER BACKED OUT';
                END
                ELSE
                BEGIN
                    UPDATE dbo.ZosPilotAccount SET Balance=Balance+@Amount WHERE AccountKey=@Credit;
                    SET @src-=@Amount;
                    SET @dst+=@Amount;
                    SET @terminal='TRANSFER COMPLETE';
                END;
            END;
            INSERT dbo.ZosPilotReceipt (RequestKey,DebitAccount,CreditAccount,Amount,Decision,Terminal,DebitAfter,CreditAfter)
                VALUES (@RequestKey,@Debit,@Credit,@Amount,@Decision,@terminal,@src,@dst);
        END;
        COMMIT;
        SELECT Terminal,DebitAfter,CreditAfter FROM dbo.ZosPilotReceipt WHERE RequestKey=@RequestKey;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
