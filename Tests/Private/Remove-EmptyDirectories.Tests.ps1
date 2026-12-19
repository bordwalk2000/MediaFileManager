<#
.SYNOPSIS
Pester unit tests for the Remove-EmptyDirectories private helper function.

.DESCRIPTION
Verifies deepest-first removal of nested empty directories, preservation of directories
containing files (including paths with square brackets), and -WhatIf dry-run behavior.

.EXAMPLE
Invoke-Pester -Path .\Tests\Private\Remove-EmptyDirectories.Tests.ps1

Runs all unit tests for Remove-EmptyDirectories.

.NOTES
Author: Bradley Herbst
Uses Pester $TestDrive for isolated temporary directory trees.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Remove-EmptyDirectories' {
    It 'removes nested empty directories while preserving folders containing files' {
        # Build a nested empty tree alongside a bracketed directory that holds a media file
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $emptyNested = Join-Path $root 'EmptyParent' 'EmptyChild' 'EmptyGrandChild'
        $nonEmpty = Join-Path $root 'Season 01 [1080p]'
        $null = New-Item -ItemType Directory -Path $emptyNested -Force
        $null = New-Item -ItemType Directory -Path $nonEmpty -Force
        $null = New-Item -ItemType File -Path (Join-Path $nonEmpty 'Episode.mkv') -Force

        Remove-EmptyDirectories -Path $root

        # Empty tree should be removed while the non-empty bracketed folder and file remain
        Test-Path -LiteralPath (Join-Path $root 'EmptyParent') | Should -BeFalse
        Test-Path -LiteralPath $nonEmpty | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $nonEmpty 'Episode.mkv') | Should -BeTrue
    }

    It 'supports -WhatIf without deleting empty directories' {
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $emptyDir = Join-Path $root 'EmptyFolder'
        $null = New-Item -ItemType Directory -Path $emptyDir -Force

        Remove-EmptyDirectories -Path $root -WhatIf

        # Confirm -WhatIf leaves the empty directory untouched
        Test-Path -LiteralPath $emptyDir | Should -BeTrue
    }
}
