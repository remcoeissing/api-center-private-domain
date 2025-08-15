param solutionName string
param location string = resourceGroup().location
param dnsZoneName string
param pepSubnetId string
param staticSiteHostname string = ''
param staticWebAppName string

resource staticSiteDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' = if (!empty(staticSiteHostname)) {
  name: 'privatelink.${dnsZoneName}'
  location: 'global'
}

resource vnetLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = if (!empty(staticSiteHostname)) {
  name: 'vnetlink-${solutionName}'
  parent: staticSiteDnsZone
  location: 'global'
  properties: {
    virtualNetwork: {
      id: resourceId('Microsoft.Network/virtualNetworks', 'vnet-${solutionName}')
    }
    registrationEnabled: false
  }
}

resource staticSitePrivateEndpoint 'Microsoft.Network/privateEndpoints@2023-05-01' = if (!empty(staticSiteHostname)) {
  name: 'pep-${staticWebAppName}'
  location: location
  properties: {
    subnet: {
      id: pepSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'staticWebAppConnection'
        properties: {
          privateLinkServiceId: resourceId('Microsoft.Web/staticSites', staticWebAppName)
          groupIds: [
            'staticSites'
          ]
        }
      }
    ]
    customDnsConfigs: []
  }
}

resource pvtEndpointDnsGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2021-05-01' = {
  parent: staticSitePrivateEndpoint
  name: staticSiteDnsZone.name
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'config1'
        properties: {
          privateDnsZoneId: staticSiteDnsZone.id
        }
      }
    ]
  }
}

output staticSiteDnsZone string = staticSiteDnsZone.id
