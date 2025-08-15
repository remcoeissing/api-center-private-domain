param solutionName string
param location string

param appgwSubnetId string

@secure()
param certPassword string

param certificates array

param appGwType array

var appGatewayName = 'agw-${solutionName}'

resource applicationGatewayPublicIP 'Microsoft.Network/publicIPAddresses@2023-09-01' = {
  name: 'pip-agw-${solutionName}'
  location: location
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    dnsSettings: {
      domainNameLabel: 'apic-${solutionName}'
    }
  }
}

resource appGateway 'Microsoft.Network/applicationGateways@2023-09-01' = {
  name: appGatewayName
  location: location
  properties: {
    sku: {
      name: 'Standard_v2'
      tier: 'Standard_v2'
      capacity: 1
    }
    gatewayIPConfigurations: [
      {
        name: 'appGatewayIpConfig'
        properties: {
          subnet: {
            id: appgwSubnetId
          }
        }
      }
    ]
    sslCertificates: [for cert in certificates: {
        name: cert.hostname
        properties: {
          data: cert.certificateData
          password: certPassword
        }
      }
    ]
    sslPolicy: {
      minProtocolVersion: 'TLSv1_2'
      policyType: 'Custom'
      cipherSuites: [
        'TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256'
        'TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384'
        'TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256'
        'TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384'
        'TLS_ECDHE_ECDSA_WITH_AES_128_CBC_SHA256'
        'TLS_ECDHE_ECDSA_WITH_AES_256_CBC_SHA384'
        'TLS_ECDHE_RSA_WITH_AES_128_CBC_SHA256'
        'TLS_ECDHE_RSA_WITH_AES_256_CBC_SHA384'
      ]
    }
    frontendIPConfigurations: [
      {
        name: 'appGwPublicFrontendIp'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: applicationGatewayPublicIP.id
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: 'https'
        properties: {
          port: 443
        }
      }
    ]
    backendAddressPools: [for gatewayItem in appGwType: {
        name: '${gatewayItem.name}-${gatewayItem.public ? 'public' : 'private'}'
        properties: {
          backendAddresses: [
            {
                fqdn: empty(gatewayItem.backendFqdn) ? gatewayItem.host : gatewayItem.backendFqdn
            }
          ]
        }
      }
    ]
    backendHttpSettingsCollection: [for gatewayItem in appGwType: {
        name: '${gatewayItem.name}-${gatewayItem.public ? 'public' : 'private'}'
        properties: {
          port: 443
          protocol: 'Https'
          cookieBasedAffinity: 'Disabled'
          pickHostNameFromBackendAddress: true
          requestTimeout: 20
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', appGatewayName, gatewayItem.name)
          }
        }
      }
    ]
    httpListeners: [for gatewayItem in appGwType: {
        name: gatewayItem.public ? '${gatewayItem.name}-public' : '${gatewayItem.name}-private'
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', appGatewayName, gatewayItem.public ? 'appGwPublicFrontendIp' : 'appGwPrivateFrontendIp')
          }
          frontendPort: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', appGatewayName, 'https')
          }
          protocol: 'Https'
          sslCertificate: {
            id: resourceId('Microsoft.Network/applicationGateways/sslCertificates', appGatewayName, gatewayItem.host)
          }
          requireServerNameIndication: true
          hostName: gatewayItem.host
        }
      }
    ]
    requestRoutingRules: [for i in range(0, length(appGwType)): {
        name: appGwType[i].public ? '${appGwType[i].name}-public' : '${appGwType[i].name}-private'
        properties: {
          ruleType: 'Basic'
          priority: 1 + i
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', appGatewayName, appGwType[i].public ? '${appGwType[i].name}-public' : '${appGwType[i].name}-private')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', appGatewayName, appGwType[i].public ? '${appGwType[i].name}-public' : '${appGwType[i].name}-private')
          }
          backendHttpSettings: {
            id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', appGatewayName, appGwType[i].public ? '${appGwType[i].name}-public' : '${appGwType[i].name}-private')
          }
          rewriteRuleSet: contains(appGwType[i], 'rewrite') ? {
            id: resourceId('Microsoft.Network/applicationGateways/rewriteRuleSets', appGatewayName,'${appGwType[i].rewrite}')
          } : null
        }
      }
    ]
    urlPathMaps: []
    probes: [for gatewayItem in appGwType: {
        name: gatewayItem.name
        properties: {
          protocol: 'Https'
          host: empty(gatewayItem.backendFqdn) ? gatewayItem.host : null
          path: gatewayItem.probeUrl
          interval: 30
          timeout: 30
          unhealthyThreshold: 3
          pickHostNameFromBackendHttpSettings: !empty(gatewayItem.backendFqdn) ? true : false
          minServers: 0
          match: {
            statusCodes: [
              '200-399'
            ]
          }
        }
      }
    ]
    enableHttp2: true
  }
}

output applicationGatewayIpAddress string = applicationGatewayPublicIP.properties.ipAddress
