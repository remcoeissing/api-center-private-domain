param solutionName string

@allowed([
  'Free'
  'Standard'
])
param apiCenterSku string = 'Free'

param location string = resourceGroup().location

resource apiCenter 'Microsoft.ApiCenter/services@2024-06-01-preview' = {
  name: 'apic-${solutionName}'
  location: location
  #disable-next-line BCP187
  sku: {
    name: apiCenterSku
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
  }
}

resource workspace 'Microsoft.ApiCenter/services/workspaces@2024-06-01-preview' = {
  name: 'default'
  parent: apiCenter
  properties: {
    title: 'Default workspace'
    description: 'Default workspace for API Center'
  }
}

output apiCenterName string = apiCenter.name
output managedIdentityPrincipalId string = apiCenter.identity.principalId
