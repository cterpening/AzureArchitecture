using './main.bicep'

param oracleLayout = {
  sid: 'OR1'
  zone: '1'
  dbHostIPv4: '10.10.2.10'
  poolSizeTiB: 4
  volumes: {
    'ora-data1': { gib: 1024, mibps: 128 }
    'ora-log': { gib: 256, mibps: 32 }
    'ora-log-mirror': { gib: 256, mibps: 32 }
    'ora-backup': { gib: 1024, mibps: 64 }
  }
}
