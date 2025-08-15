# Post-provision script to output application gateway IP and domains
param(
  [string]$EnvName
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Fail($Message) {
  Write-Error $Message
  exit 1
}

# Resolve repo root relative to this script's folder
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot '../../')
$azureDir = Join-Path $repoRoot '.azure'

# Determine azd environment folder
if (-not [string]::IsNullOrWhiteSpace($EnvName)) {
  $envFolder = Join-Path $azureDir $EnvName
} elseif ($env:AZURE_ENV_NAME) {
  $envFolder = Join-Path $azureDir $env:AZURE_ENV_NAME
} else {
  # Try to detect single environment folder
  $subdirs = Get-ChildItem -Path $azureDir -Directory -ErrorAction SilentlyContinue
  if ($subdirs.Count -eq 1) { $envFolder = $subdirs[0].FullName }
}

if (-not $envFolder -or -not (Test-Path $envFolder)) {
  Fail "Unable to determine azd environment folder. Set AZURE_ENV_NAME or pass -EnvName."
}

$configPath = Join-Path $envFolder 'config.json'
if (-not (Test-Path $configPath)) {
  Fail "Environment config not found: $configPath"
}

Write-Host "[preprovision] Using azd environment config: $configPath" -ForegroundColor Cyan

$config = Get-Content -Raw -Path $configPath | ConvertFrom-Json
$params = $config.infra.parameters

# Retrieve application gateway IP
Write-Host "Fetching Application Gateway IP..."
$appGatewayIP = $env:applicationGatewayIpAddress

# Output information
Write-Host "Application Gateway IP: $appGatewayIP"
Write-Host "Domains to configure:"
Write-Host " - Data Plane: $($params.apiCenterDataPlaneCustomDomain)"
Write-Host " - Hosted Portal: $($params.apiCenterHostedPortalCustomDomain)"
Write-Host " - Self-Hosted Portal: $($params.apiCenterSelfHostedPortalCustomDomain)"
Write-Host ""
Write-Host "Host file entries:"
Write-Host "$appGatewayIP $($config.infra.parameters.apiCenterDataPlaneCustomDomain)"
Write-Host "$appGatewayIP $($config.infra.parameters.apiCenterHostedPortalCustomDomain)"
Write-Host "$appGatewayIP $($config.infra.parameters.apiCenterSelfHostedPortalCustomDomain)"