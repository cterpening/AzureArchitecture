using '../bicep/main.bicep'

param workload = 'sasgrid'
param serviceLevel = 'Ultra'
param poolSizeTiB = 4
param volumeSizeGiB = 2048
param producerExport = {
  clientCidr: '10.10.2.0/28'
  bootstrapRoot: false
}
