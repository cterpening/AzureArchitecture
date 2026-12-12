CREATE TABLE dbo.MfControl (
    stream_name varchar(32) PRIMARY KEY,
    watermark bigint NOT NULL CHECK (watermark >= 0)
);
INSERT INTO dbo.MfControl(stream_name,watermark) VALUES ('CUSTOMER',0);
CREATE TABLE dbo.MfStage (
    RUN_ID varchar(36) NOT NULL,
    CHANGE_ID bigint NOT NULL,
    OP char(1) NOT NULL CHECK (OP IN ('I','U','D')),
    CUSTOMER_ID varchar(24) NOT NULL,
    CREDIT_CENTS bigint NULL,
    PRIMARY KEY (RUN_ID, CHANGE_ID)
);
CREATE TABLE dbo.MfCustomer (
    customer_id varchar(24) PRIMARY KEY,
    credit_cents bigint NOT NULL,
    change_id bigint NOT NULL
);
GO
CREATE PROCEDURE dbo.MfApply @run_id varchar(36), @low bigint, @high bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        IF @low IS NULL OR @high IS NULL OR @low < 0 OR @high < @low
            THROW 51401, 'Invalid source window, check retention and source identity', 1;
        -- Serialize checkpoints for the stream, including concurrent manual procedure calls.
        UPDATE dbo.MfControl SET watermark=watermark WHERE stream_name='CUSTOMER';
        DECLARE @current bigint;
        SELECT @current=watermark FROM dbo.MfControl WHERE stream_name='CUSTOMER';
        IF @current IS NULL OR (@current <> @low AND @current <> @high)
            THROW 51402, 'Stale or missing target checkpoint', 1;
        IF @current < @high
        BEGIN
            IF (SELECT COUNT_BIG(*) FROM dbo.MfStage WHERE RUN_ID=@run_id) <> @high-@low
               OR EXISTS (SELECT 1 FROM dbo.MfStage WHERE RUN_ID=@run_id AND (CHANGE_ID<=@low OR CHANGE_ID>@high))
                THROW 51403, 'Incomplete staged source window', 1;
            DECLARE @seq bigint=@low, @op char(1), @customer varchar(24), @credit bigint;
            WHILE @seq < @high
            BEGIN
                SET @seq=@seq+1;
                SELECT @op=OP,@customer=CUSTOMER_ID,@credit=CREDIT_CENTS
                  FROM dbo.MfStage WHERE RUN_ID=@run_id AND CHANGE_ID=@seq;
                IF (@op IN ('I','U') AND (@credit IS NULL OR @credit<0)) OR (@op='D' AND @credit IS NOT NULL)
                    THROW 51404, 'Invalid journal amount', 1;
                IF @op='I'
                    INSERT INTO dbo.MfCustomer(customer_id,credit_cents,change_id) VALUES (@customer,@credit,@seq);
                ELSE
                BEGIN
                    IF NOT EXISTS (SELECT 1 FROM dbo.MfCustomer WHERE customer_id=@customer)
                        THROW 51405, 'Update or delete has no target row', 1;
                    IF @op='U'
                        UPDATE dbo.MfCustomer SET credit_cents=@credit,change_id=@seq WHERE customer_id=@customer;
                    ELSE
                        DELETE FROM dbo.MfCustomer WHERE customer_id=@customer;
                END;
            END;
            UPDATE dbo.MfControl SET watermark=@high WHERE stream_name='CUSTOMER';
        END;
        DELETE FROM dbo.MfStage WHERE RUN_ID=@run_id;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
