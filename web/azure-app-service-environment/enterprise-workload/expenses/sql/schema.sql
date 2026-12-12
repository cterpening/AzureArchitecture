IF SCHEMA_ID('expenses') IS NULL EXEC('CREATE SCHEMA expenses AUTHORIZATION dbo')
GO
IF OBJECT_ID('expenses.EmployeeDirectory', 'U') IS NULL
  CREATE TABLE expenses.EmployeeDirectory (
    Employee uniqueidentifier PRIMARY KEY,
    ManagerName nvarchar(100) NOT NULL,
    ManagerEmail nvarchar(254) NOT NULL
  )
GO
IF OBJECT_ID('expenses.Reports', 'U') IS NULL
  CREATE TABLE expenses.Reports (
    Employee uniqueidentifier NOT NULL, ReportId uniqueidentifier NOT NULL,
    AmountCents int NOT NULL CHECK (AmountCents BETWEEN 1 AND 100000000),
    Description nvarchar(200) NOT NULL, ManagerName nvarchar(100) NOT NULL, ManagerEmail nvarchar(254) NOT NULL,
    CreatedUtc datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_ExpenseReport PRIMARY KEY (Employee, ReportId)
  )
GO
CREATE OR ALTER PROCEDURE expenses.LookupManager @Employee uniqueidentifier AS
  SELECT ManagerName AS managerName, ManagerEmail AS managerEmail FROM expenses.EmployeeDirectory WHERE Employee = @Employee
GO
CREATE OR ALTER PROCEDURE expenses.ReadReport @Employee uniqueidentifier, @ReportId uniqueidentifier AS
  SELECT ReportId AS reportId, AmountCents AS amountCents, Description AS description, ManagerName AS managerName, ManagerEmail AS managerEmail
  FROM expenses.Reports WHERE Employee = @Employee AND ReportId = @ReportId
GO
CREATE OR ALTER PROCEDURE expenses.Submit
  @Employee uniqueidentifier, @ReportId uniqueidentifier, @AmountCents int, @Description nvarchar(200),
  @ManagerName nvarchar(100), @ManagerEmail nvarchar(254)
AS
BEGIN
  SET NOCOUNT ON
  SET XACT_ABORT ON
  DECLARE @created bit = 0
  BEGIN TRANSACTION
  IF EXISTS (SELECT 1 FROM expenses.Reports WITH (UPDLOCK, HOLDLOCK) WHERE Employee = @Employee AND ReportId = @ReportId)
  BEGIN
    IF NOT EXISTS (SELECT 1 FROM expenses.Reports WHERE Employee = @Employee AND ReportId = @ReportId AND AmountCents = @AmountCents AND Description COLLATE Latin1_General_100_BIN2 = @Description)
      THROW 51009, 'Idempotency conflict', 1
  END
  ELSE
  BEGIN
    IF NOT EXISTS (SELECT 1 FROM expenses.EmployeeDirectory WITH (HOLDLOCK) WHERE Employee = @Employee AND ManagerName = @ManagerName AND ManagerEmail = @ManagerEmail)
      THROW 51010, 'Manager changed', 1
    INSERT INTO expenses.Reports (Employee, ReportId, AmountCents, Description, ManagerName, ManagerEmail)
      VALUES (@Employee, @ReportId, @AmountCents, @Description, @ManagerName, @ManagerEmail)
    SET @created = 1
  END
  COMMIT TRANSACTION
  SELECT @created AS created, ReportId AS reportId, AmountCents AS amountCents, Description AS description, ManagerName AS managerName, ManagerEmail AS managerEmail
  FROM expenses.Reports WHERE Employee = @Employee AND ReportId = @ReportId
END
GO
IF DATABASE_PRINCIPAL_ID('expense_web') IS NULL CREATE ROLE expense_web
IF DATABASE_PRINCIPAL_ID('expense_directory') IS NULL CREATE ROLE expense_directory
GRANT EXECUTE ON OBJECT::expenses.Submit TO expense_web
GRANT EXECUTE ON OBJECT::expenses.ReadReport TO expense_web
GRANT EXECUTE ON OBJECT::expenses.LookupManager TO expense_directory
GO
