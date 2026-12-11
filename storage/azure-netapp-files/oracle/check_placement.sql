-- Run with SQL*Plus on the intended database using an authorized read-only catalog account.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SELECT name, db_unique_name, open_mode, log_mode FROM v$database;
SELECT name FROM v$datafile ORDER BY name;
SELECT group#, member FROM v$logfile ORDER BY group#, member;
SELECT name, space_limit, space_used FROM v$recovery_file_dest;
SELECT svrname, dirname, nfsversion FROM v$dnfs_servers ORDER BY svrname, dirname;
