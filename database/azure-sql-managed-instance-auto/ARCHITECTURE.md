# Architecture — Azure SQL Managed Instance Auto-failover

## Overview

Azure SQL Managed Instance provides a fully managed SQL Server engine in a dedicated VNet. This pattern deploys a primary MI with failover-ready configuration.

## Security Controls

- VNet isolation with dedicated subnet delegation
- System-assigned managed identity
- No public endpoint
- NSG and route table for MI traffic
