# Architecture — Azure HDInsight

## Pattern
Managed open-source analytics for Hadoop, Spark, Hive, HBase, and Kafka.

## Key Design Decisions

1. **ADLS Gen2 HNS** — hierarchical namespace for Hadoop-compatible storage
2. **Standard tier** — HA with 2 head nodes
3. **HDInsight 5.1** running Apache Hadoop 3.3
4. **Auto-scaling** — configure min/max worker nodes for cost optimization
