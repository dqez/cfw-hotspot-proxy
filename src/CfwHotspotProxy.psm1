Set-StrictMode -Version Latest

function Get-CfwDefaultConfigPath {
  Join-Path $HOME '.config\cfw-hotspot-proxy\config.json'
}

function Get-HotspotProxyConfig {
  [CmdletBinding()]
  param(
    [string] $ConfigPath = (Get-CfwDefaultConfigPath)
  )

  if (-not (Test-Path -LiteralPath $ConfigPath)) {
    throw "Config not found: $ConfigPath. Run Set-HotspotProxyConfig first."
  }

  $raw = Get-Content -LiteralPath $ConfigPath -Raw -ErrorAction Stop
  $config = $raw | ConvertFrom-Json -ErrorAction Stop
  $propertyNames = @($config.PSObject.Properties.Name)

  if ((-not ($propertyNames -contains 'ProfilePath')) -or (-not $config.ProfilePath)) {
    throw "Config is missing ProfilePath: $ConfigPath"
  }

  if ((-not ($propertyNames -contains 'Controller')) -or (-not $config.Controller)) {
    throw "Config is missing Controller: $ConfigPath"
  }

  if (-not ($propertyNames -contains 'Secret')) {
    $config | Add-Member -NotePropertyName Secret -NotePropertyValue ''
  }

  if ((-not ($propertyNames -contains 'ProxyUrl')) -or (-not $config.ProxyUrl)) {
    $config | Add-Member -NotePropertyName ProxyUrl -NotePropertyValue 'http://127.0.0.1:7890' -Force
  }

  if ((-not ($propertyNames -contains 'NoProxy')) -or (-not $config.NoProxy)) {
    $config | Add-Member -NotePropertyName NoProxy -NotePropertyValue 'localhost,127.0.0.1' -Force
  }

  if (-not ($propertyNames -contains 'ProxyName')) {
    $config | Add-Member -NotePropertyName ProxyName -NotePropertyValue ''
  }

  $config
}

function Set-HotspotProxyConfig {
  [CmdletBinding()]
  param(
    [string] $ConfigPath = (Get-CfwDefaultConfigPath),

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $ProfilePath,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $Controller,

    [string] $Secret = '',

    [ValidateNotNullOrEmpty()]
    [string] $ProxyUrl = 'http://127.0.0.1:7890',

    [ValidateNotNullOrEmpty()]
    [string] $NoProxy = 'localhost,127.0.0.1',

    [string] $ProxyName = ''
  )

  $parent = Split-Path -Parent $ConfigPath
  if ($parent) {
    New-Item -ItemType Directory -Path $parent -Force | Out-Null
  }

  $config = [ordered]@{
    ProfilePath = $ProfilePath
    Controller = $Controller
    Secret = $Secret
    ProxyUrl = $ProxyUrl
    NoProxy = $NoProxy
    ProxyName = $ProxyName
  }

  $config | ConvertTo-Json | Set-Content -LiteralPath $ConfigPath -Encoding UTF8
  Get-HotspotProxyConfig -ConfigPath $ConfigPath
}

function Update-HotspotProxyProfile {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $ProfilePath,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $Gateway,

    [string] $ProxyName = '',

    [switch] $NoBackup
  )

  if (-not (Test-Path -LiteralPath $ProfilePath)) {
    throw "Clash profile not found: $ProfilePath"
  }

  $lines = @(Get-Content -LiteralPath $ProfilePath -ErrorAction Stop)
  $targetIndex = -1

  if ($ProxyName) {
    $escapedProxyName = [regex]::Escape($ProxyName)
    $namePattern = "^\s*-\s*name:\s*[""']?${escapedProxyName}[""']?\s*$"

    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match $namePattern) {
        for ($j = $i + 1; $j -lt $lines.Count; $j++) {
          if ($lines[$j] -match '^\s*-\s*name:\s*') {
            break
          }

          if ($lines[$j] -match '^\s*server:\s*') {
            $targetIndex = $j
            break
          }
        }

        break
      }
    }

    if ($targetIndex -lt 0) {
      throw "No server: line found for ProxyName '$ProxyName' in Clash profile: $ProfilePath"
    }
  }
  else {
    $serverIndexes = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match '^\s*server:\s*') {
        $serverIndexes += $i
      }
    }

    if ($serverIndexes.Count -eq 0) {
      throw "No server: line found in Clash profile: $ProfilePath"
    }

    if ($serverIndexes.Count -gt 1) {
      throw 'Clash profile contains multiple server: lines. Set ProxyName to avoid updating the wrong node.'
    }

    $targetIndex = $serverIndexes[0]
  }

  $backupPath = "$ProfilePath.bak"
  if (-not $NoBackup) {
    Copy-Item -LiteralPath $ProfilePath -Destination $backupPath -Force
  }

  $indent = ([regex]::Match($lines[$targetIndex], '^\s*')).Value
  $lines[$targetIndex] = "${indent}server: $Gateway"
  $newContent = $lines -join "`r`n"
  Set-Content -LiteralPath $ProfilePath -Value $newContent -Encoding UTF8

  [pscustomobject]@{
    ProfilePath = $ProfilePath
    Gateway = $Gateway
    ProxyName = $ProxyName
    BackupPath = if ($NoBackup) { $null } else { $backupPath }
    Content = $newContent
  }
}

function Resolve-HotspotGateway {
  [CmdletBinding()]
  param()

  if (-not (Get-Command Get-NetIPConfiguration -ErrorAction SilentlyContinue)) {
    throw 'Get-NetIPConfiguration is not available. Run this module on Windows, or pass -Gateway explicitly.'
  }

  $wifi = Get-NetIPConfiguration |
    Where-Object {
      $_.NetAdapter.Status -eq 'Up' -and
      $_.IPv4DefaultGateway -and
      $_.NetAdapter.InterfaceDescription -match 'Wireless|Wi-Fi|802\.11'
    } |
    Select-Object -First 1

  if (-not $wifi) {
    throw 'No active Wi-Fi adapter with an IPv4 default gateway was found.'
  }

  $gateway = $wifi.IPv4DefaultGateway.NextHop
  if (-not $gateway) {
    throw 'Could not read the Wi-Fi default gateway.'
  }

  $gateway
}

function Invoke-HotspotProxyReload {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $Controller,

    [string] $Secret = '',

    [Parameter(Mandatory = $true)]
    [ValidateNotNull()]
    [string] $Content
  )

  $headers = @{}
  if ($Secret) {
    $headers.Authorization = "Bearer $Secret"
  }

  $body = @{ payload = $Content } | ConvertTo-Json -Compress

  Invoke-RestMethod `
    -Method Put `
    -Uri "http://$Controller/configs?force=true" `
    -Headers $headers `
    -ContentType 'application/json' `
    -Body $body | Out-Null
}

function Set-CfwProxyEnvironment {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $ProxyUrl,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $NoProxy
  )

  Remove-Item Env:ALL_PROXY -ErrorAction SilentlyContinue
  Remove-Item Env:all_proxy -ErrorAction SilentlyContinue

  $env:HTTP_PROXY = $ProxyUrl
  $env:HTTPS_PROXY = $ProxyUrl
  $env:http_proxy = $ProxyUrl
  $env:https_proxy = $ProxyUrl
  $env:NO_PROXY = $NoProxy
  $env:no_proxy = $NoProxy
}

function Enable-HotspotProxy {
  [CmdletBinding()]
  param(
    [string] $ConfigPath = (Get-CfwDefaultConfigPath),

    [string] $Gateway,

    [switch] $SkipReload
  )

  $config = Get-HotspotProxyConfig -ConfigPath $ConfigPath

  if (-not $Gateway) {
    $Gateway = Resolve-HotspotGateway
  }

  $profileUpdate = Update-HotspotProxyProfile -ProfilePath $config.ProfilePath -Gateway $Gateway -ProxyName $config.ProxyName

  if (-not $SkipReload) {
    try {
      Invoke-HotspotProxyReload -Controller $config.Controller -Secret $config.Secret -Content $profileUpdate.Content
    }
    catch {
      Write-Warning "Profile was updated, but Clash reload failed: $($_.Exception.Message)"
      return
    }
  }

  Set-CfwProxyEnvironment -ProxyUrl $config.ProxyUrl -NoProxy $config.NoProxy
  Write-Host "Proxy ON -> $($config.ProxyUrl) | Hotspot gateway -> $Gateway" -ForegroundColor Green
}

function Disable-HotspotProxy {
  [CmdletBinding()]
  param()

  Remove-Item Env:HTTP_PROXY -ErrorAction SilentlyContinue
  Remove-Item Env:HTTPS_PROXY -ErrorAction SilentlyContinue
  Remove-Item Env:http_proxy -ErrorAction SilentlyContinue
  Remove-Item Env:https_proxy -ErrorAction SilentlyContinue
  Remove-Item Env:NO_PROXY -ErrorAction SilentlyContinue
  Remove-Item Env:no_proxy -ErrorAction SilentlyContinue
  Remove-Item Env:ALL_PROXY -ErrorAction SilentlyContinue
  Remove-Item Env:all_proxy -ErrorAction SilentlyContinue

  Write-Host 'Proxy OFF' -ForegroundColor Green
}

Set-Alias -Name proxy-on -Value Enable-HotspotProxy
Set-Alias -Name proxy-off -Value Disable-HotspotProxy

Export-ModuleMember `
  -Function Get-HotspotProxyConfig, Set-HotspotProxyConfig, Update-HotspotProxyProfile, Enable-HotspotProxy, Disable-HotspotProxy `
  -Alias proxy-on, proxy-off
