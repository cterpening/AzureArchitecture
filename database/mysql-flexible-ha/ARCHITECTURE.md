# Architecture — Azure Database for MySQL Flexible Server HA
## Overview
MySQL Flexible Server with Zone-Redundant HA maintains a synchronous standby in a different AZ. On primary failure, automatic failover promotes the standby (~60s). Combined with geo-redundant backup, this provides RPO=0 for AZ failures and cross-region PITR.

## References
- [MySQL Flexible Server HA](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/concepts-high-availability)
