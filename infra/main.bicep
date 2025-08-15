targetScope = 'subscription'

param solutionName string

@allowed([
  'Free'
  'Standard'
])
param apiCenterSku string = 'Standard'

param location string = deployment().location

param useManagedPortal bool

param useSelfHostedPortal bool

param apiCenterDataPlaneCustomDomain string
param apiCenterHostedPortalCustomDomain string
param apiCenterSelfHostedPortalCustomDomain string

param virtualNetworkAddressSpacePrefix string = '10.0.0.0/16'
param virtualNetworkApplicationGatewaySubnetAddressSpacePrefix string = '10.0.0.0/24'
param virtualNetworkApiCenterSubnetAddressSpacePrefix string = '10.0.1.0/24'

@secure()
param certificatePassword string

resource apicResourceGroup 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: 'rg-${solutionName}'
  location: location
}

module apiCenter 'api-center.bicep' = {
  name: 'apiCenter'
  scope: apicResourceGroup
  params: {
    solutionName: solutionName
    location: location
    apiCenterSku: apiCenterSku
  }
}

module apiCenterFrontend 'static-web-app.bicep' = if (useSelfHostedPortal) {
  name: 'staticWebApp'
  scope: apicResourceGroup
  params: {
    solutionName: solutionName
    location: location
    sku: 'Standard'
  }
}

module networkInfrastructure 'vnet.bicep' = {
  name: 'networkInfrastructure'
  scope: apicResourceGroup
  params: {
    solutionName: solutionName
    location: location
    virtualNetworkAddressSpacePrefix: virtualNetworkAddressSpacePrefix
    virtualNetworkApplicationGatewaySubnetAddressSpacePrefix: virtualNetworkApplicationGatewaySubnetAddressSpacePrefix
    virtualNetworkApiCenterSubnetAddressSpacePrefix: virtualNetworkApiCenterSubnetAddressSpacePrefix
  }
}

module dns 'static-web-app-pep.bicep' = if (useSelfHostedPortal) {
  name: 'static-web-app-pep'
  scope: apicResourceGroup
  params: {
    solutionName: solutionName
    location: location
    staticSiteHostname: apiCenterFrontend.outputs.defaultHostname
    dnsZoneName: apiCenterFrontend.outputs.dnsZoneName
    pepSubnetId: networkInfrastructure.outputs.apicSubnetId
    staticWebAppName: apiCenterFrontend.outputs.staticWebAppName
  }
}

var applicationGatewayConfiguration = concat(
  [
    {
      name: 'apiCenter'
      host: apiCenterDataPlaneCustomDomain
      backendFqdn: '${apiCenter.outputs.apiCenterName}.data.${location}.azure-apicenter.ms'
      probeUrl: '/'
      public: true
    }
  ],
  useManagedPortal == true
    ? [
        {
          name: 'apiCenterPortal'
          host: apiCenterHostedPortalCustomDomain
          backendFqdn: '${apiCenter.outputs.apiCenterName}.portal.${location}.azure-apicenter.ms'
          probeUrl: '/'
          public: true
        }
      ]
    : [],
  useSelfHostedPortal == true
    ? [
        {
          name: 'apiCenterSelfHostedPortal'
          host: apiCenterSelfHostedPortalCustomDomain
          backendFqdn: apiCenterFrontend.outputs.defaultHostname
          probeUrl: '/'
          public: true
        }
      ]
    : []
)

var certificates = concat(
  [
    {
      hostname: apiCenterDataPlaneCustomDomain
      certificateData: loadFileAsBase64('certificates/dataPlane.pfx')
    }
  ],
  useManagedPortal
    ? [
        {
          hostname: apiCenterHostedPortalCustomDomain
          certificateData: loadFileAsBase64('certificates/portal.pfx')
        }
      ]
    : [],
  useSelfHostedPortal
    ? [
        {
          hostname: apiCenterSelfHostedPortalCustomDomain
          certificateData: loadFileAsBase64('certificates/selfhosted-portal.pfx')
        }
      ]
    : []
)

module applicationGateway 'application-gateway.bicep' = {
  name: 'applicationGateway'
  scope: apicResourceGroup
  params: {
    solutionName: solutionName
    location: location
    appgwSubnetId: networkInfrastructure.outputs.agwSubnetId
    certPassword: certificatePassword
    appGwType: applicationGatewayConfiguration
    certificates: certificates
  }
}

output applicationGatewayIpAddress string = applicationGateway.outputs.applicationGatewayIpAddress
