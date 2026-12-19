<#
.SYNOPSIS
Runs the full Pester test suite for MediaFileManager.

.DESCRIPTION
Verifies Pester v5+ is available and executes all *.Tests.ps1 files under the Tests directory
using detailed output.

.PARAMETER CI
Exits the PowerShell process with a non-zero exit code if any tests fail.

.PARAMETER PassThru
Returns the Pester test result object so calling scripts (such as Start-ModuleBuild.ps1) can inspect pass/fail counts.

.EXAMPLE
.\Tests\Invoke-Tests.ps1

Runs all unit and module tests in the Tests folder.

.EXAMPLE
.\Tests\Invoke-Tests.ps1 -PassThru

Runs all tests and returns the Pester result object.

.EXAMPLE
.\Tests\Invoke-Tests.ps1 -CI

Runs all tests and exits with a non-zero code if any test fails.

.NOTES
Requires Pester 5.0 or higher.
#>
#Requires -Version 7.0
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
[CmdletBinding()]
param(
    # Exit the host process with a failure code when any test fails
    [Parameter()]
    [switch]
    $CI,

    # Return the Pester result object to the caller
    [Parameter()]
    [switch]
    $PassThru
)

# Configure Pester v5/v6 run options targeting the Tests directory
$config = New-PesterConfiguration
$config.Run.Path = $PSScriptRoot
$config.Output.Verbosity = 'Detailed'

if ($CI) {
    $config.Run.Exit = $true
}

if ($PassThru) {
    $config.Run.PassThru = $true
}

# Execute the test suite
Invoke-Pester -Configuration $config
