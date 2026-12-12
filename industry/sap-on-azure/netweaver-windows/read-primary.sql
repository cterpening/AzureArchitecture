-- Run through the SAP database listener using Windows integrated authentication.
-- Requires permission to view replica, group, database and listener metadata.
SELECT CONVERT(nvarchar(36), ag.group_id) AS group_id,
       CONVERT(nvarchar(36), db.group_database_id) AS database_id,
       primary_replica.replica_server_name AS primary_server,
       secondary_replica.replica_server_name AS secondary_server,
       listener.dns_name AS listener_name
FROM sys.availability_databases_cluster AS db
JOIN sys.availability_groups AS ag ON ag.group_id = db.group_id
JOIN sys.availability_group_listeners AS listener ON listener.group_id = db.group_id
JOIN sys.dm_hadr_database_replica_states AS p
  ON p.group_database_id = db.group_database_id AND p.is_local = 1
JOIN sys.availability_replicas AS primary_replica ON primary_replica.replica_id = p.replica_id
JOIN sys.dm_hadr_database_replica_states AS s
  ON s.group_database_id = db.group_database_id AND s.is_local = 0
JOIN sys.availability_replicas AS secondary_replica ON secondary_replica.replica_id = s.replica_id
WHERE db.database_name = DB_NAME() AND listener.dns_name = @listener
  AND sys.fn_hadr_is_primary_replica(DB_NAME()) = 1
  AND primary_replica.availability_mode_desc = 'SYNCHRONOUS_COMMIT'
  AND secondary_replica.availability_mode_desc = 'SYNCHRONOUS_COMMIT'
  AND s.synchronization_state_desc = 'SYNCHRONIZED' AND s.is_suspended = 0;
