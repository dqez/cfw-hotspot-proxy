[CmdletBinding()]
param(
  [string] $ModuleName = 'CfwHotspotProxy',
  [string] $RepositoryRawUrl,
  [switch] $AddToProfile,
  [switch] $Force
)

$ErrorActionPreference = 'Stop'

function Get-ModuleInstallRoot {
  $documents = [Environment]::GetFolderPath('MyDocuments')
  if ($PSVersionTable.PSEdition -eq 'Core') {
    return (Join-Path $documents 'PowerShell\Modules')
  }

  Join-Path $documents 'WindowsPowerShell\Modules'
}

$moduleRoot = Join-Path (Get-ModuleInstallRoot) $ModuleName
$versionRoot = Join-Path $moduleRoot '0.1.0'
$localSource = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'src' } else { $null }

if ((Test-Path -LiteralPath $versionRoot) -and -not $Force) {
  throw "Module already installed at $versionRoot. Re-run with -Force to overwrite."
}

New-Item -ItemType Directory -Path $versionRoot -Force | Out-Null

if ($localSource -and (Test-Path -LiteralPath $localSource)) {
  Copy-Item -LiteralPath (Join-Path $localSource "$ModuleName.psm1") -Destination $versionRoot -Force
  Copy-Item -LiteralPath (Join-Path $localSource "$ModuleName.psd1") -Destination $versionRoot -Force
}
elseif ($RepositoryRawUrl) {
  Invoke-WebRequest -Uri "$RepositoryRawUrl/src/$ModuleName.psm1" -OutFile (Join-Path $versionRoot "$ModuleName.psm1")
  Invoke-WebRequest -Uri "$RepositoryRawUrl/src/$ModuleName.psd1" -OutFile (Join-Path $versionRoot "$ModuleName.psd1")
}
else {
  throw 'Cannot find local src directory. Pass -RepositoryRawUrl when running this installer from a remote script.'
}

if ($AddToProfile) {
  $profileDir = Split-Path -Parent $PROFILE
  if ($profileDir) {
    New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
  }

  $profileLine = "Import-Module $ModuleName"
  if (-not (Test-Path -LiteralPath $PROFILE)) {
    New-Item -ItemType File -Path $PROFILE -Force | Out-Null
  }

  $profileContent = Get-Content -LiteralPath $PROFILE -Raw -ErrorAction SilentlyContinue
  if ($profileContent -notmatch [regex]::Escape($profileLine)) {
    Add-Content -LiteralPath $PROFILE -Value "`n$profileLine"
  }
}

Import-Module $ModuleName -Force

Write-Host "Installed $ModuleName to $versionRoot" -ForegroundColor Green
Write-Host 'Next: run Set-HotspotProxyConfig with your Clash profile path, controller, and secret.'
