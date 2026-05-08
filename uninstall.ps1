[CmdletBinding(SupportsShouldProcess = $true)]
param(
  [string] $ModuleName = 'CfwHotspotProxy',
  [string] $ModuleBasePath,
  [string] $ProfilePath = $PROFILE,
  [switch] $RemoveProfileImport
)

$ErrorActionPreference = 'Stop'

function Get-DefaultModuleBasePath {
  $documents = [Environment]::GetFolderPath('MyDocuments')
  if ($PSVersionTable.PSEdition -eq 'Core') {
    return (Join-Path $documents 'PowerShell\Modules')
  }

  Join-Path $documents 'WindowsPowerShell\Modules'
}

if (-not $ModuleBasePath) {
  $ModuleBasePath = Get-DefaultModuleBasePath
}

$modulePath = Join-Path $ModuleBasePath $ModuleName

if (Test-Path -LiteralPath $modulePath) {
  if ($PSCmdlet.ShouldProcess($modulePath, 'Remove installed module directory')) {
    Remove-Item -LiteralPath $modulePath -Recurse -Force
    Write-Host "Removed module directory: $modulePath" -ForegroundColor Green
  }
}
else {
  Write-Host "Module directory not found: $modulePath" -ForegroundColor Yellow
}

if ($RemoveProfileImport -and (Test-Path -LiteralPath $ProfilePath)) {
  $lines = @(Get-Content -LiteralPath $ProfilePath)
  $escapedModuleName = [regex]::Escape($ModuleName)
  $filtered = @(
    $lines | Where-Object {
      $_ -notmatch "^\s*Import-Module\s+['""]?${escapedModuleName}['""]?\s*$"
    }
  )

  if ($filtered.Count -ne $lines.Count) {
    if ($PSCmdlet.ShouldProcess($ProfilePath, "Remove Import-Module $ModuleName line")) {
      Set-Content -LiteralPath $ProfilePath -Value ($filtered -join "`r`n") -Encoding UTF8
      Write-Host "Removed Import-Module $ModuleName from profile: $ProfilePath" -ForegroundColor Green
    }
  }
}
