# Pre-provision validation for certificates
# - Verifies expected PFX files exist under infra/certificates
# - Verifies CERTIFICATEPASSWORD is set in environment
# - Attempts to open each PFX with the provided password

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
if (-not $params) { Fail "Invalid config.json: missing 'infra.parameters'" }
$certDir = Join-Path $repoRoot 'infra/certificates'

# Build expected domain list from config parameters and feature flags
$domains = @()
if ($params.apiCenterDataPlaneCustomDomain) {
    $domains += 'dataPlane'
}
if ($params.useManagedPortal -eq $true -and $params.apiCenterHostedPortalCustomDomain) {
    $domains += 'portal'
}
if ($params.useSelfHostedPortal -eq $true -and $params.apiCenterSelfHostedPortalCustomDomain) {
    $domains += 'selfhosted-portal'
}

$expectedCerts = $domains | ForEach-Object { $_.Trim() + '.pfx' }

Write-Host "[preprovision] Validating certificates in: $certDir" -ForegroundColor Cyan

if (-not (Test-Path -Path $certDir -PathType Container)) {
  Fail "Certificates folder not found: $certDir"
}

$missing = @()
foreach ($name in $expectedCerts) {
  $path = Join-Path $certDir $name
  if (-not (Test-Path -Path $path -PathType Leaf)) { $missing += $name }
}

if ($missing.Count -gt 0) {
  Fail ("Missing certificate file(s): " + ($missing -join ', '))
}

# CERTIFICATEPASSWORD should be provided by azd env (maps from Bicep param 'certificatePassword').
# Handle both Windows (case-insensitive) and POSIX (case-sensitive) shells, then fall back to config.json if needed.
$certPassword = $env:CERTIFICATEPASSWORD
if ([string]::IsNullOrWhiteSpace($certPassword)) { $certPassword = $env:certificatePassword }
if ([string]::IsNullOrWhiteSpace($certPassword)) { $certPassword = $env:CertificatePassword }
if ([string]::IsNullOrWhiteSpace($certPassword)) { $certPassword = [string]$params.certificatePassword }
if ([string]::IsNullOrWhiteSpace($certPassword)) {
  Fail "Certificate password not found. Set env var with 'azd env set certificatePassword <value>' or add to environment config."
}

# Try to open each PFX with the password to validate correctness
foreach ($name in $expectedCerts) {
  $path = Join-Path $certDir $name
  try {
    # Loading the certificate will throw if the password is incorrect or the PFX is invalid
    $cert = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new(
      $path,
      $certPassword,
      [System.Security.Cryptography.X509Certificates.X509KeyStorageFlags]::DefaultKeySet
    )
    if (-not $cert.HasPrivateKey) {
      Fail "Certificate '$name' was loaded but doesn't contain a private key."
    }
    Write-Host "Validated PFX: $name (Subject: $($cert.Subject))" -ForegroundColor Green
  }
  catch {
    Fail "Failed to open '$name' with provided CERTIFICATEPASSWORD. $_"
  }
}

Write-Host "All certificates are present and password validated." -ForegroundColor Green
