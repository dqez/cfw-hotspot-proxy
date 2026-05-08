$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$manifestPath = Join-Path $repoRoot 'src/CfwHotspotProxy.psd1'

Describe 'CfwHotspotProxy module' {
  $testRoot = Join-Path $env:TEMP ('cfw-hotspot-proxy-tests-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $testRoot -Force | Out-Null

  It 'imports the module manifest' {
    { Import-Module $manifestPath -Force -ErrorAction Stop } | Should Not Throw
  }

  It 'writes and reads config from an explicit config path' {
    Import-Module $manifestPath -Force
    $configPath = Join-Path $testRoot 'config.json'

    Set-HotspotProxyConfig `
      -ConfigPath $configPath `
      -ProfilePath 'C:\Users\Example\.config\clash\profiles\profile.yml' `
      -Controller '127.0.0.1:51366' `
      -Secret 'test-secret' `
      -ProxyUrl 'http://127.0.0.1:7890' `
      -NoProxy 'localhost,127.0.0.1' `
      -ProxyName 'Hotspot' | Out-Null

    $config = Get-HotspotProxyConfig -ConfigPath $configPath

    $config.ProfilePath | Should Be 'C:\Users\Example\.config\clash\profiles\profile.yml'
    $config.Controller | Should Be '127.0.0.1:51366'
    $config.Secret | Should Be 'test-secret'
    $config.ProxyUrl | Should Be 'http://127.0.0.1:7890'
    $config.NoProxy | Should Be 'localhost,127.0.0.1'
    $config.ProxyName | Should Be 'Hotspot'
  }

  It 'fills optional defaults when reading an older config file' {
    Import-Module $manifestPath -Force
    $configPath = Join-Path $testRoot 'old-config.json'
    @{
      ProfilePath = 'C:\Users\Example\.config\clash\profiles\profile.yml'
      Controller = '127.0.0.1:51366'
    } | ConvertTo-Json | Set-Content -Path $configPath -Encoding UTF8

    $config = Get-HotspotProxyConfig -ConfigPath $configPath

    $config.Secret | Should Be ''
    $config.ProxyUrl | Should Be 'http://127.0.0.1:7890'
    $config.NoProxy | Should Be 'localhost,127.0.0.1'
    $config.ProxyName | Should Be ''
  }

  It 'updates the first server line in a Clash profile and preserves indentation' {
    Import-Module $manifestPath -Force
    $profilePath = Join-Path $testRoot 'profile.yml'
    @(
      'mixed-port: 7890'
      'dns:'
      '  server: 192.168.1.1'
      '  enhanced-mode: fake-ip'
    ) | Set-Content -Path $profilePath -Encoding UTF8

    Update-HotspotProxyProfile -ProfilePath $profilePath -Gateway '172.20.10.1' | Out-Null

    $updated = Get-Content -Path $profilePath
    $updated[2] | Should Be '  server: 172.20.10.1'
  }

  It 'updates only the server line for the configured proxy name' {
    Import-Module $manifestPath -Force
    $profilePath = Join-Path $testRoot 'profile-with-proxy-name.yml'
    @(
      'proxies:'
      '  - name: Other'
      '    type: socks5'
      '    server: 192.168.1.10'
      '  - name: Hotspot'
      '    type: socks5'
      '    server: 192.168.1.20'
    ) | Set-Content -Path $profilePath -Encoding UTF8

    Update-HotspotProxyProfile -ProfilePath $profilePath -Gateway '172.20.10.1' -ProxyName 'Hotspot' | Out-Null

    $updated = Get-Content -Path $profilePath
    $updated[3] | Should Be '    server: 192.168.1.10'
    $updated[6] | Should Be '    server: 172.20.10.1'
  }

  It 'creates a backup before updating a Clash profile' {
    Import-Module $manifestPath -Force
    $profilePath = Join-Path $testRoot 'profile-backup.yml'
    'server: 192.168.1.1' | Set-Content -Path $profilePath -Encoding UTF8

    Update-HotspotProxyProfile -ProfilePath $profilePath -Gateway '172.20.10.1' | Out-Null

    $backupPath = "$profilePath.bak"
    Test-Path -Path $backupPath | Should Be $true
    (Get-Content -Path $backupPath -Raw).Trim() | Should Be 'server: 192.168.1.1'
  }

  It 'throws when multiple server lines exist without a proxy name' {
    Import-Module $manifestPath -Force
    $profilePath = Join-Path $testRoot 'profile-many-servers.yml'
    @(
      'proxies:'
      '  - name: One'
      '    server: 192.168.1.10'
      '  - name: Two'
      '    server: 192.168.1.20'
    ) | Set-Content -Path $profilePath -Encoding UTF8

    $threw = $false
    try {
      Update-HotspotProxyProfile -ProfilePath $profilePath -Gateway '172.20.10.1' -ErrorAction Stop
    }
    catch {
      $threw = $true
      $_.Exception.Message | Should Match 'multiple server'
    }

    $threw | Should Be $true
  }

  It 'throws when the Clash profile does not contain a server line' {
    Import-Module $manifestPath -Force
    $profilePath = Join-Path $testRoot 'profile-without-server.yml'
    'mixed-port: 7890' | Set-Content -Path $profilePath -Encoding UTF8

    $threw = $false
    try {
      Update-HotspotProxyProfile -ProfilePath $profilePath -Gateway '172.20.10.1' -ErrorAction Stop
    }
    catch {
      $threw = $true
      $_.Exception.Message | Should Match 'No server'
    }

    $threw | Should Be $true
  }

  It 'sets proxy environment variables when enabled with a supplied gateway' {
    Import-Module $manifestPath -Force
    $configPath = Join-Path $testRoot 'enable-config.json'
    $profilePath = Join-Path $testRoot 'enable-profile.yml'
    'server: 192.168.1.1' | Set-Content -Path $profilePath -Encoding UTF8

    Set-HotspotProxyConfig `
      -ConfigPath $configPath `
      -ProfilePath $profilePath `
      -Controller '127.0.0.1:51366' `
      -Secret 'test-secret' `
      -ProxyUrl 'http://127.0.0.1:7890' `
      -NoProxy 'localhost,127.0.0.1' | Out-Null

    Enable-HotspotProxy -ConfigPath $configPath -Gateway '172.20.10.1' -SkipReload | Out-Null

    $env:HTTP_PROXY | Should Be 'http://127.0.0.1:7890'
    $env:HTTPS_PROXY | Should Be 'http://127.0.0.1:7890'
    $env:http_proxy | Should Be 'http://127.0.0.1:7890'
    $env:https_proxy | Should Be 'http://127.0.0.1:7890'
    $env:NO_PROXY | Should Be 'localhost,127.0.0.1'
    $env:no_proxy | Should Be 'localhost,127.0.0.1'
    $env:ALL_PROXY | Should Be $null
    $env:all_proxy | Should Be $null
  }

  It 'uses the configured proxy name when enabling proxy' {
    Import-Module $manifestPath -Force
    $configPath = Join-Path $testRoot 'enable-proxy-name-config.json'
    $profilePath = Join-Path $testRoot 'enable-proxy-name-profile.yml'
    @(
      'proxies:'
      '  - name: Other'
      '    server: 192.168.1.10'
      '  - name: Hotspot'
      '    server: 192.168.1.20'
    ) | Set-Content -Path $profilePath -Encoding UTF8

    Set-HotspotProxyConfig `
      -ConfigPath $configPath `
      -ProfilePath $profilePath `
      -Controller '127.0.0.1:51366' `
      -Secret 'test-secret' `
      -ProxyUrl 'http://127.0.0.1:7890' `
      -NoProxy 'localhost,127.0.0.1' `
      -ProxyName 'Hotspot' | Out-Null

    Enable-HotspotProxy -ConfigPath $configPath -Gateway '172.20.10.1' -SkipReload | Out-Null

    $updated = Get-Content -Path $profilePath
    $updated[2] | Should Be '    server: 192.168.1.10'
    $updated[4] | Should Be '    server: 172.20.10.1'
  }

  It 'clears proxy environment variables when disabled' {
    Import-Module $manifestPath -Force
    $env:HTTP_PROXY = 'http://127.0.0.1:7890'
    $env:HTTPS_PROXY = 'http://127.0.0.1:7890'
    $env:http_proxy = 'http://127.0.0.1:7890'
    $env:https_proxy = 'http://127.0.0.1:7890'
    $env:NO_PROXY = 'localhost,127.0.0.1'
    $env:no_proxy = 'localhost,127.0.0.1'
    $env:ALL_PROXY = 'http://127.0.0.1:7890'
    $env:all_proxy = 'http://127.0.0.1:7890'

    Disable-HotspotProxy | Out-Null

    $env:HTTP_PROXY | Should Be $null
    $env:HTTPS_PROXY | Should Be $null
    $env:http_proxy | Should Be $null
    $env:https_proxy | Should Be $null
    $env:NO_PROXY | Should Be $null
    $env:no_proxy | Should Be $null
    $env:ALL_PROXY | Should Be $null
    $env:all_proxy | Should Be $null
  }

  It 'uninstalls the module from a supplied module base path and removes profile import' {
    $moduleBase = Join-Path $testRoot 'modules'
    $moduleInstall = Join-Path $moduleBase 'CfwHotspotProxy'
    $profilePath = Join-Path $testRoot 'profile.ps1'
    New-Item -ItemType Directory -Path $moduleInstall -Force | Out-Null
    'placeholder' | Set-Content -Path (Join-Path $moduleInstall 'marker.txt') -Encoding UTF8
    @(
      'Write-Host "before"'
      'Import-Module CfwHotspotProxy'
      'Write-Host "after"'
    ) | Set-Content -Path $profilePath -Encoding UTF8

    & (Join-Path $repoRoot 'uninstall.ps1') `
      -ModuleName 'CfwHotspotProxy' `
      -ModuleBasePath $moduleBase `
      -ProfilePath $profilePath `
      -RemoveProfileImport | Out-Null

    Test-Path -Path $moduleInstall | Should Be $false
    (Get-Content -Path $profilePath -Raw) | Should Not Match 'Import-Module CfwHotspotProxy'
  }

  Remove-Item -Path $testRoot -Recurse -Force -ErrorAction SilentlyContinue
}
