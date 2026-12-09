using './main.bicep'

// Enable root only when preparing the directory on a fresh volume.
param producerExport = {
  clientCidr: '10.10.2.15/32'
  bootstrapRoot: true
}
