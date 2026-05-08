# Contributing

Thanks for helping improve CFW Hotspot Proxy.

## Local setup

```powershell
Import-Module .\src\CfwHotspotProxy.psd1 -Force
Invoke-Pester -Script .\tests\CfwHotspotProxy.Tests.ps1
```

## Guidelines

- Do not include real Clash secrets, local profile paths, or private network details in issues, tests, or examples.
- Keep commands compatible with Windows PowerShell 5.1 unless there is a strong reason to require PowerShell 7.
- Add or update Pester tests for behavior changes.
- Keep public command names verb-based and discoverable with `Get-Command -Module CfwHotspotProxy`.

## Pull requests

Before opening a pull request, run:

```powershell
Invoke-Pester -Script .\tests\CfwHotspotProxy.Tests.ps1
```

If available, also run:

```powershell
@('.\src', '.\install.ps1', '.\uninstall.ps1') | ForEach-Object {
    Invoke-ScriptAnalyzer -Path $_ -Recurse -Severity Warning,Error
}
```
