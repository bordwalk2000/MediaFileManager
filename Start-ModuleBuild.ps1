<#
.SYNOPSIS
Tests and builds the MediaFileManager PowerShell module into the Output directory.

.DESCRIPTION
Runs the Pester test suite via Tests\Invoke-Tests.ps1 to verify all module scripts have tests
and pass before compiling Source\MediaFileManager.psd1 into Output\MediaFileManager using ModuleBuilder.

.PARAMETER Version
Optional semantic version override for the built module. Defaults to the ModuleVersion defined in Source\MediaFileManager.psd1.

.PARAMETER SkipTests
Bypasses running the Pester test suite before building the module.

.EXAMPLE
.\Start-ModuleBuild.ps1

Runs all Pester tests and, if every test passes, builds the module using the manifest version.

.EXAMPLE
.\Start-ModuleBuild.ps1 -Version 1.0.0

Runs all Pester tests and builds the module with an explicit version override.

.NOTES
Requires the ModuleBuilder and Pester modules (install via Install-Requirements.ps1).
#>
#Requires -Module ModuleBuilder
[CmdletBinding()]
param(
    # Default to the version declared in the source module manifest
    [Parameter()]
    [version]
    $Version = (Import-PowerShellDataFile (Join-Path $PSScriptRoot 'Source' 'MediaFileManager.psd1')).ModuleVersion,

    # Optional escape hatch to skip pre-build Pester checks
    [Parameter()]
    [switch]
    $SkipTests
)

# Gate the build on a clean Pester test run unless explicitly skipped
if (-not $SkipTests) {
    $testRunner = Join-Path $PSScriptRoot 'Tests' 'Invoke-Tests.ps1'
    if (-not (Test-Path -LiteralPath $testRunner -PathType Leaf)) {
        throw "Pester test runner not found at '$testRunner'."
    }

    Write-Verbose 'Running pre-build Pester test suite...'
    $testResult = & $testRunner -PassThru

    if ($null -eq $testResult -or $testResult.Result -ne 'Passed' -or $testResult.FailedCount -gt 0) {
        $failedCount = if ($null -ne $testResult) { $testResult.FailedCount } else { 'unknown' }
        throw "Module build aborted: $failedCount Pester test(s) failed."
    }
}

# Splat cross-platform paths and build parameters for ModuleBuilder
$params = @{
    SourcePath = Join-Path $PSScriptRoot 'Source' 'MediaFileManager.psd1'
    CopyPaths  = @((Join-Path $PSScriptRoot 'README.md'))
    Version    = $Version
}

# Compile the module into Output\MediaFileManager\<Version>
Build-Module @params
