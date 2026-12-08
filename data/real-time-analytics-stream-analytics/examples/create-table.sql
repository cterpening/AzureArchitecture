-- Create table for Stream Analytics output
-- Run this script in your Azure SQL Database before starting the Stream Analytics job

IF OBJECT_ID(N'dbo.AggregatedEvents', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.AggregatedEvents (
        Id BIGINT IDENTITY(1,1) PRIMARY KEY,
        EventType NVARCHAR(50) NOT NULL,
        EventCount INT NOT NULL,
        AvgValue DECIMAL(18,2),
        MinValue DECIMAL(18,2),
        MaxValue DECIMAL(18,2),
        WindowEnd DATETIME2 NOT NULL,
        ProcessedAt DATETIME2 DEFAULT GETUTCDATE(),
        INDEX IX_WindowEnd (WindowEnd DESC),
        INDEX IX_EventType (EventType),
        INDEX IX_ProcessedAt (ProcessedAt DESC)
    );
END;
GO

-- Create a view for recent aggregations
CREATE OR ALTER VIEW dbo.RecentAggregations AS
SELECT TOP 1000
    EventType,
    EventCount,
    AvgValue,
    MinValue,
    MaxValue,
    WindowEnd,
    ProcessedAt
FROM dbo.AggregatedEvents
ORDER BY WindowEnd DESC;
GO

-- Sample queries

-- Get latest aggregations by event type
SELECT
    EventType,
    EventCount,
    AvgValue,
    MinValue,
    MaxValue,
    WindowEnd
FROM dbo.AggregatedEvents
WHERE WindowEnd >= DATEADD(hour, -1, GETUTCDATE())
ORDER BY WindowEnd DESC, EventType;

-- Get hourly summary
SELECT
    DATETRUNC(hour, WindowEnd) AS Hour,
    EventType,
    SUM(CAST(EventCount AS BIGINT)) AS TotalEvents,
    SUM(AvgValue * EventCount) / NULLIF(SUM(CAST(EventCount AS BIGINT)), 0) AS OverallAvg,
    MIN(MinValue) AS OverallMin,
    MAX(MaxValue) AS OverallMax
FROM dbo.AggregatedEvents
WHERE WindowEnd >= DATEADD(day, -1, GETUTCDATE())
GROUP BY DATETRUNC(hour, WindowEnd), EventType
ORDER BY Hour, EventType;

-- Get event type distribution
SELECT
    EventType,
    COUNT(*) AS WindowCount,
    SUM(CAST(EventCount AS BIGINT)) AS TotalEvents,
    SUM(AvgValue * EventCount) / NULLIF(SUM(CAST(EventCount AS BIGINT)), 0) AS AvgValue,
    MIN(MinValue) AS MinValue,
    MAX(MaxValue) AS MaxValue
FROM dbo.AggregatedEvents
WHERE WindowEnd >= DATEADD(day, -7, GETUTCDATE())
GROUP BY EventType
ORDER BY TotalEvents DESC;

-- Made with Bob
