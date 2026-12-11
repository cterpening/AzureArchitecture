-- Install once on the read-write failover-group database.
CREATE TABLE dbo.FinanceReplaySource (
    EventId bigint NOT NULL PRIMARY KEY CHECK (EventId > 0),
    RecordKey nvarchar(80) NOT NULL,
    AmountCents bigint NOT NULL
);
CREATE TABLE dbo.FinanceReplayResult (
    EventId bigint NOT NULL PRIMARY KEY,
    RecordKey nvarchar(80) NOT NULL,
    AmountCents bigint NOT NULL
);
CREATE TABLE dbo.FinanceReplayControl (
    FeedId int NOT NULL PRIMARY KEY CHECK (FeedId = 1),
    ActiveFactory sysname NOT NULL,
    StandbyFactory sysname NOT NULL,
    Epoch bigint NOT NULL DEFAULT 1,
    LastEventId bigint NOT NULL DEFAULT 0,
    PublishedRows bigint NOT NULL DEFAULT 0,
    LastRecordKey nvarchar(80) NULL,
    CHECK (ActiveFactory <> StandbyFactory)
);
CREATE TABLE dbo.FinanceReplayReceipt (
    RunId uniqueidentifier NOT NULL PRIMARY KEY,
    Factory sysname NOT NULL,
    Epoch bigint NOT NULL,
    PreviousEventId bigint NOT NULL,
    LastEventId bigint NOT NULL,
    CopiedRows int NOT NULL,
    PublishedRows bigint NOT NULL,
    LastRecordKey nvarchar(80) NULL
);
GO
CREATE PROCEDURE dbo.ReplayFinanceRange @RunId uniqueidentifier, @BatchSize int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @RunId IS NULL OR @BatchSize IS NULL OR @BatchSize NOT BETWEEN 1 AND 10000
        THROW 51001, 'Supply a run ID and a batch size from 1 through 10000.', 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        -- Acquire an exclusive row lock before reading any checkpoint or source rows.
        -- The promotion transaction competes for this same row.
        UPDATE dbo.FinanceReplayControl SET ActiveFactory = ActiveFactory
        WHERE FeedId = 1 AND ActiveFactory = USER_NAME();
        IF @@ROWCOUNT <> 1
            THROW 51002, 'The SQL caller is not the active factory for this feed.', 1;

        IF EXISTS (SELECT 1 FROM dbo.FinanceReplayReceipt WHERE RunId = @RunId AND Factory <> USER_NAME())
            THROW 51003, 'The run ID already belongs to another factory.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.FinanceReplayReceipt WHERE RunId = @RunId)
        BEGIN
            DECLARE @previous bigint, @last bigint, @published bigint, @copied int, @epoch bigint, @lastKey nvarchar(80);
            SELECT @previous = LastEventId, @published = PublishedRows, @lastKey = LastRecordKey, @epoch = Epoch
            FROM dbo.FinanceReplayControl WHERE FeedId = 1;

            DECLARE @batch TABLE (EventId bigint NOT NULL PRIMARY KEY, RecordKey nvarchar(80) NOT NULL, AmountCents bigint NOT NULL);
            INSERT INTO @batch (EventId, RecordKey, AmountCents)
            SELECT TOP (@BatchSize) EventId, RecordKey, AmountCents FROM dbo.FinanceReplaySource
            WHERE EventId > @previous ORDER BY EventId;
            SELECT @copied = COUNT(*), @last = COALESCE(MAX(EventId), @previous) FROM @batch;
            IF @last - @previous <> @copied
                THROW 51004, 'A source offset is missing. Restore the contiguous feed before advancing.', 1;
            IF @copied > 0
                SELECT @lastKey = RecordKey FROM @batch WHERE EventId = @last;
            INSERT INTO dbo.FinanceReplayResult (EventId, RecordKey, AmountCents)
            SELECT EventId, RecordKey, AmountCents FROM @batch;
            SET @published = @published + @copied;
            UPDATE dbo.FinanceReplayControl
            SET LastEventId = @last, PublishedRows = @published, LastRecordKey = @lastKey WHERE FeedId = 1;
            INSERT INTO dbo.FinanceReplayReceipt (RunId, Factory, Epoch, PreviousEventId, LastEventId, CopiedRows, PublishedRows, LastRecordKey)
            VALUES (@RunId, USER_NAME(), @epoch, @previous, @last, @copied, @published, @lastKey);
        END;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
    SELECT Factory, Epoch, PreviousEventId, LastEventId, CopiedRows, PublishedRows, LastRecordKey
    FROM dbo.FinanceReplayReceipt WHERE RunId = @RunId;
END;
GO
CREATE PROCEDURE dbo.SwitchFinanceFactory @ExpectedActive sysname, @NextFactory sysname, @ExpectedEpoch bigint,
    @ExpectedEventId bigint, @ExpectedPublishedRows bigint
AS
BEGIN
    SET NOCOUNT ON;
    -- Compare and swap. A stale operator request or a concurrent writer must be reconciled first.
    UPDATE dbo.FinanceReplayControl
    SET ActiveFactory = StandbyFactory, StandbyFactory = ActiveFactory, Epoch = Epoch + 1
    WHERE FeedId = 1 AND ActiveFactory = @ExpectedActive AND StandbyFactory = @NextFactory
        AND Epoch = @ExpectedEpoch AND LastEventId = @ExpectedEventId AND PublishedRows = @ExpectedPublishedRows;
    IF @@ROWCOUNT <> 1
        THROW 51005, 'Factory, epoch or checkpoint differs from the recorded cutover evidence.', 1;
END;
GO
