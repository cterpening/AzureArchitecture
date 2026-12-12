-- Run as the Entra SQL administrator using sqlcmd -b and the object IDs from the IaC outputs.
DECLARE @web uniqueidentifier = CONVERT(uniqueidentifier, '$(WebPrincipal)')
DECLARE @directory uniqueidentifier = CONVERT(uniqueidentifier, '$(DirectoryPrincipal)')
IF @web = @directory THROW 51001, 'Use distinct workload identities', 1
DECLARE @principals TABLE (dbuser sysname, principal uniqueidentifier, dbrole sysname)
INSERT @principals VALUES ('expenses-web',@web,'expense_web'), ('expenses-directory',@directory,'expense_directory')
DECLARE @name sysname, @id uniqueidentifier, @role sysname, @cmd nvarchar(max)
DECLARE identities CURSOR LOCAL FAST_FORWARD FOR SELECT dbuser,principal,dbrole FROM @principals
OPEN identities
FETCH NEXT FROM identities INTO @name,@id,@role
WHILE @@FETCH_STATUS = 0
BEGIN
  IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = @name AND sid <> CONVERT(binary(16), @id))
    THROW 51002, 'Existing SQL principal belongs to another identity', 1
  IF DATABASE_PRINCIPAL_ID(@name) IS NULL
  BEGIN
    SET @cmd = 'CREATE USER ' + QUOTENAME(@name) + ' WITH SID = ' + CONVERT(varchar(34), CONVERT(binary(16),@id), 1) + ', TYPE = E'
    EXEC(@cmd)
  END
  IF IS_ROLEMEMBER(@role,@name) = 0
  BEGIN
    SET @cmd = 'ALTER ROLE ' + QUOTENAME(@role) + ' ADD MEMBER ' + QUOTENAME(@name)
    EXEC(@cmd)
  END
  FETCH NEXT FROM identities INTO @name,@id,@role
END
CLOSE identities
DEALLOCATE identities
GO
