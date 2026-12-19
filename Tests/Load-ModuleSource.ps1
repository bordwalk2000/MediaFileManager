<#
.SYNOPSIS
Loads all MediaFileManager Private and Public functions into the current session for Pester tests.

.DESCRIPTION
Locates the repository root relative to the Tests directory and dot-sources every Private and Public
function so unit and integration tests can mock and invoke them directly.

.EXAMPLE
. (Join-Path $PSScriptRoot 'Load-ModuleSource.ps1')

Loads all module functions into the caller's Pester BeforeAll scope.

.NOTES
Used by BeforeAll blocks across the Pester test suite.
#>
[CmdletBinding()]
param()

# Resolve repository root one level above Tests/
$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$privateDir = Join-Path $repoRoot 'Source' 'Private'
$publicDir = Join-Path $repoRoot 'Source' 'Public'

# Dot-source all private helper functions
Get-ChildItem -LiteralPath $privateDir -Filter '*.ps1' -File | ForEach-Object {
    . $_.FullName
}

# Dot-source all public exported functions
Get-ChildItem -LiteralPath $publicDir -Filter '*.ps1' -File | ForEach-Object {
    . $_.FullName
}
