@{
  RootModule = 'CfwHotspotProxy.psm1'
  ModuleVersion = '0.1.0'
  GUID = 'b4d10b45-0c1c-4f31-9a7e-9567b9cf9015'
  Author = 'Quysp'
  CompanyName = 'Community'
  Copyright = '(c) Quysp and contributors. All rights reserved.'
  Description = 'PowerShell helpers for updating a selected Clash profile server to the active Wi-Fi hotspot gateway and toggling proxy environment variables.'
  PowerShellVersion = '5.1'
  FunctionsToExport = @(
    'Get-HotspotProxyConfig',
    'Set-HotspotProxyConfig',
    'Update-HotspotProxyProfile',
    'Enable-HotspotProxy',
    'Disable-HotspotProxy'
  )
  CmdletsToExport = @()
  VariablesToExport = @()
  AliasesToExport = @('proxy-on', 'proxy-off')
  PrivateData = @{
    PSData = @{
      Tags = @('clash', 'proxy', 'hotspot', 'powershell')
      LicenseUri = 'https://opensource.org/license/mit'
      ProjectUri = 'https://github.com/dqez/cfw-hotspot-proxy'
      ReleaseNotes = 'Initial OSS module packaging with ProxyName targeting, profile backup, installer, uninstaller, tests, and CI.'
    }
  }
}
