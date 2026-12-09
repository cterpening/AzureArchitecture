IF OBJECT_ID(N'dbo.WtGate', N'U') IS NULL
BEGIN
  CREATE TABLE dbo.WtGate (Bucket int NOT NULL PRIMARY KEY, Ticket int NOT NULL);
  DECLARE @i int = 0;
  WHILE @i < 64
  BEGIN
    INSERT dbo.WtGate (Bucket, Ticket) VALUES (@i, 0);
    SET @i = @i + 1;
  END;
END;
GO
IF OBJECT_ID(N'dbo.WtItem', N'U') IS NULL
  CREATE TABLE dbo.WtItem (
    ItemKey char(64) NOT NULL PRIMARY KEY,
    Revision int NOT NULL,
    ItemValue nvarchar(1024) NULL
  );
GO
IF OBJECT_ID(N'dbo.WtCommand', N'U') IS NULL
BEGIN
  CREATE TABLE dbo.WtCommand (
    ItemKey char(64) NOT NULL,
    CommandId char(36) NOT NULL,
    PayloadHash char(64) NOT NULL,
    Revision int NOT NULL,
    Pending bit NOT NULL,
    LastAttempt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_WtCommand PRIMARY KEY (ItemKey, CommandId)
  );
  CREATE INDEX IX_WtCommand_pending ON dbo.WtCommand (Pending, LastAttempt);
END;
GO
