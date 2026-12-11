-- Use SQLCMD mode. Supply the actual storage account name from the deployment.
SELECT item_id, stock, source_lsn, source_order
FROM OPENROWSET(
    BULK 'https://$(StorageAccount).dfs.core.windows.net/cdc-validated/tables/inventory',
    FORMAT = 'DELTA'
) AS inventory
WHERE deleted = 0
ORDER BY item_id;
