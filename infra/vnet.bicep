param solutionName string
param location string = resourceGroup().location
param virtualNetworkAddressSpacePrefix string
param virtualNetworkApplicationGatewaySubnetAddressSpacePrefix string
param virtualNetworkApiCenterSubnetAddressSpacePrefix string

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-07-01' = {
  name: 'vnet-${solutionName}'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        virtualNetworkAddressSpacePrefix
      ]
    }
  }
}

resource subnetAppGw 'Microsoft.Network/virtualNetworks/subnets@2024-07-01' = {
  name: 'snet-appgw'
  parent: virtualNetwork
  properties: {
    addressPrefix: virtualNetworkApplicationGatewaySubnetAddressSpacePrefix
  }
}

resource subnetApic 'Microsoft.Network/virtualNetworks/subnets@2024-07-01' = {
  name: 'snet-apic'
  parent: virtualNetwork
  properties: {
    addressPrefix: virtualNetworkApiCenterSubnetAddressSpacePrefix
  }
}

output vnetId string = virtualNetwork.id
output vnetName string = virtualNetwork.name
output apicSubnetId string = subnetApic.id
output agwSubnetId string = subnetAppGw.id
