<#
.SYNOPSIS
Installs required PowerShell modules for building and testing MediaFileManager.

.DESCRIPTION
Checks for the presence of required build and test dependencies (ModuleBuilder and Pester) and
installs any missing modules into the current user's PowerShell module scope.

.EXAMPLE
.\Install-Requirements.ps1

Checks for required modules and installs any that are missing.

.NOTES
Installs ModuleBuilder and Pester into CurrentUser scope.
#>
[CmdletBinding()]
param()

# List of modules needed to build and test MediaFileManager
$modules = @('ModuleBuilder', 'Pester')

foreach ($m in $modules) {
    try {
        # Verify whether the module is already installed
        $null = Get-InstalledModule -Name $m -ErrorAction Stop
    }
    catch {
        # Install missing module for the current user without requiring elevation
        Write-Information "Installing $m" -InformationAction Continue
        Install-Module -Name $m -Scope CurrentUser -Force
    }
}
