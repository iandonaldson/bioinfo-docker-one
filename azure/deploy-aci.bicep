// =============================================================================
// Azure Bicep template – GTEx RNA-seq Container Instance
//
// Deploy:
//   az deployment group create \
//     --resource-group gtex-rnaseq-rg \
//     --template-file azure/deploy-aci.bicep \
//     --parameters \
//         ghcrUsername=iandonaldson \
//         ghcrToken=<your-ghcr-pat> \
//         storageAccountName=gtexrnaseqdata
// =============================================================================

@description('GitHub Container Registry username')
param ghcrUsername string

@secure()
@description('GitHub PAT with read:packages scope')
param ghcrToken string

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Name of the container instance')
param containerName string = 'gtex-rnaseq'

@description('Docker image to pull from GHCR')
param imageName string = 'ghcr.io/${ghcrUsername}/bioinfo-docker-one:latest'

@description('Number of vCPUs')
param cpuCores int = 4

@description('Memory in GB')
param memoryGb int = 16

@description('Storage account name for persistent data (3-24 lowercase alphanumeric)')
param storageAccountName string

// ── Storage Account ──────────────────────────────────────────────────────────
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
}

resource fileService 'Microsoft.Storage/storageAccounts/fileServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
}

resource fileShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-01-01' = {
  parent: fileService
  name: 'workspace'
  properties: {
    shareQuota: 512   // GB
  }
}

// ── Container Instance ───────────────────────────────────────────────────────
resource containerGroup 'Microsoft.ContainerInstance/containerGroups@2023-05-01' = {
  name: containerName
  location: location
  properties: {
    osType: 'Linux'
    restartPolicy: 'Never'
    imageRegistryCredentials: [
      {
        server: 'ghcr.io'
        username: ghcrUsername
        password: ghcrToken
      }
    ]
    volumes: [
      {
        name: 'workspace-data'
        azureFile: {
          shareName: fileShare.name
          storageAccountName: storageAccount.name
          storageAccountKey: storageAccount.listKeys().keys[0].value
        }
      }
    ]
    containers: [
      {
        name: containerName
        properties: {
          image: imageName
          resources: {
            requests: {
              cpu: cpuCores
              memoryInGB: memoryGb
            }
          }
          volumeMounts: [
            {
              name: 'workspace-data'
              mountPath: '/workspace/data'
            }
          ]
          environmentVariables: [
            { name: 'LANG',            value: 'C.UTF-8' }
            { name: 'LC_ALL',          value: 'C.UTF-8' }
            { name: '_JAVA_OPTIONS',   value: '-Xmx12g' }
          ]
          command: [
            '/bin/bash'
          ]
        }
      }
    ]
  }
}

output containerGroupName string = containerGroup.name
output storageAccountName string = storageAccount.name
