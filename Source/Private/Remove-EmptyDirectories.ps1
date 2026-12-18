<#
.SYNOPSIS
Removes empty directories from the specified path.

.DESCRIPTION
The `Remove-EmptyDirectories` function removes directories that do not contain any files.
It recursively traverses the specified path to identify and remove empty directories.

.PARAMETER Path
The path from which empty directories will be removed. This parameter is mandatory and must be a valid path.

.EXAMPLE
Remove-EmptyDirectories -Path '.\Friends (1994)'

Removes all directories under '.\Friends (1994)' that contain no files.

.NOTES
Author: Bradley Herbst
Created: March 12th, 2018

Use this function with caution, as it will permanently remove empty directories and all empty subdirectories.
#>
Function Remove-EmptyDirectories {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute(
        'PSUseSingularNouns',
        '',
        Justification = 'Preserves existing internal function name for backward compatibility.'
    )]
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]
        $Path
    )

    # Resolve against PowerShell's current location rather than .NET process CWD
    $resolvedPath = (Resolve-Path -LiteralPath $Path).ProviderPath

    # Sort deepest paths first so child directories are processed before parents
    Get-ChildItem -LiteralPath $resolvedPath -Directory -Recurse |
        Sort-Object { $_.FullName.Length } -Descending |
        Where-Object {
            # Verify directory still exists and contains zero files anywhere beneath it
            (Test-Path -LiteralPath $_.FullName) -and
            $null -eq (Get-ChildItem -LiteralPath $_.FullName -File -Recurse | Select-Object -First 1)
        } |
        ForEach-Object {
            # Respect -WhatIf / -Confirm before deleting
            if ($PSCmdlet.ShouldProcess($_.FullName, 'Remove empty directory')) {
                Remove-Item -LiteralPath $_.FullName -Recurse -Force
            }
        }
}
