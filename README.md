# CFW Hotspot Proxy

PowerShell helpers for Clash/Clash for Windows users who connect through a Wi-Fi hotspot. The module updates the selected `server:` line in a Clash profile to the active Wi-Fi gateway, reloads Clash, and sets proxy environment variables for the current PowerShell session.

## Why

Mobile hotspots often expose a gateway such as `172.20.10.1`, and that value can change across devices or networks. This module replaces the hard-coded `$PROFILE` function pattern with a reusable PowerShell module and local config file.

## Install

From a local clone:

```powershell
.\install.ps1 -AddToProfile
```

From GitHub:

```powershell
$repo = 'https://raw.githubusercontent.com/dqez/cfw-hotspot-proxy/main'
& ([scriptblock]::Create((irm "$repo/install.ps1"))) -RepositoryRawUrl $repo -AddToProfile
```

If you do not add the module to `$PROFILE`, import it manually:

```powershell
Import-Module CfwHotspotProxy
```

## Configure

Do not commit your real Clash secret. Store it locally with:

```powershell
Set-HotspotProxyConfig `
  -ProfilePath "$HOME\.config\clash\profiles\your-profile.yml" `
  -Controller "127.0.0.1:51366" `
  -Secret "<your-clash-secret>" `
  -ProxyUrl "http://127.0.0.1:7890" `
  -NoProxy "localhost,127.0.0.1" `
  -ProxyName "Hotspot"
```

By default, config is saved to:

```text
$HOME\.config\cfw-hotspot-proxy\config.json
```

`ProxyName` is recommended when your Clash profile contains more than one proxy node with a `server:` field. Without `ProxyName`, the module only updates profiles that contain exactly one `server:` line.

## Usage

```powershell
proxy-on
proxy-off
```

Equivalent command names:

```powershell
Enable-HotspotProxy
Disable-HotspotProxy
```

For testing or unusual network setups, pass the gateway explicitly and skip Clash reload:

```powershell
Enable-HotspotProxy -Gateway "172.20.10.1" -SkipReload
```

Before writing the profile, the module creates a backup next to it:

```text
profile.yml.bak
```

## Uninstall

```powershell
.\uninstall.ps1 -RemoveProfileImport
```

## Commands

| Command | Purpose |
| --- | --- |
| `Set-HotspotProxyConfig` | Writes local config. |
| `Get-HotspotProxyConfig` | Reads local config. |
| `Update-HotspotProxyProfile` | Updates one `server:` line in a Clash profile and creates a `.bak` backup. |
| `Enable-HotspotProxy` | Detects the Wi-Fi gateway, updates profile, reloads Clash, and sets env proxy variables. |
| `Disable-HotspotProxy` | Clears proxy env variables. |
| `proxy-on` | Alias for `Enable-HotspotProxy`. |
| `proxy-off` | Alias for `Disable-HotspotProxy`. |

## Notes

`Enable-HotspotProxy` changes environment variables only in the current PowerShell process. New terminals need to run `proxy-on` again.

The module expects Windows networking cmdlets for automatic gateway detection. On other platforms, use `-Gateway`.

## Development

Run tests:

```powershell
Invoke-Pester -Script .\tests\CfwHotspotProxy.Tests.ps1
```

Optional linting:

```powershell
Install-Module PSScriptAnalyzer -Scope CurrentUser
@('.\src', '.\install.ps1', '.\uninstall.ps1') | ForEach-Object {
    Invoke-ScriptAnalyzer -Path $_ -Recurse
}
```
# cfw-hotspot-proxy
