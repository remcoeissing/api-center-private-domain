param solutionName string
param location string = resourceGroup().location

@allowed([
  'Free'
  'Standard'
])
param sku string = 'Standard'

var staticSiteHostname = staticWebApp.properties.defaultHostname
var dnsZoneName = substring(staticSiteHostname, indexOf(staticSiteHostname, '.') + 1)

resource staticWebApp 'Microsoft.Web/staticSites@2024-11-01' = {
  name: 'sw-apic-${solutionName}'
  location: location
  sku: {
    name: sku
    tier: sku
  }
  properties: {
    publicNetworkAccess: 'Disabled'
  }
}

output defaultHostname string = staticSiteHostname
output dnsZoneName string =  dnsZoneName
output staticWebAppName string = staticWebApp.name
