<#
.SYNOPSIS
Pester unit tests for the New-MovieSubFolders public function.

.DESCRIPTION
Verifies creation of all 8 standard Plex/Jellyfin special-features subfolders directly inside
SaveLocation, alongside an optional -MovieFolderName parent, via multi-item pipeline input,
and under -WhatIf dry-run mode.

.EXAMPLE
Invoke-Pester -Path .\Tests\Public\New-MovieSubFolders.Tests.ps1

Runs all tests for New-MovieSubFolders.

.NOTES
Author: Bradley Herbst
Uses Pester $TestDrive for isolated temporary directories.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path $PSScriptRoot -Parent) 'Load-ModuleSource.ps1')

    # Expected special features folders created by New-MovieSubFolders
    $script:ExpectedSubFolders = @(
        'Behind The Scenes',
        'Deleted Scenes',
        'Featurettes',
        'Interviews',
        'Scenes',
        'Shorts',
        'Trailers',
        'Other'
    )
}

Describe 'New-MovieSubFolders' {
    It 'creates all 8 special features subfolders directly in SaveLocation' {
        # Include '[4K]' brackets to verify wildcard-safe path creation
        $movieDir = Join-Path $TestDrive ([guid]::NewGuid().ToString()) 'Matrix, The (1999) [4K]'
        $null = New-Item -ItemType Directory -Path $movieDir -Force

        # Verify no noisy DirectoryInfo objects leak onto the pipeline
        $output = New-MovieSubFolders -SaveLocation $movieDir
        $output | Should -BeNullOrEmpty

        foreach ($folder in $script:ExpectedSubFolders) {
            Test-Path -LiteralPath (Join-Path $movieDir $folder) -PathType Container | Should -BeTrue
        }
    }

    It 'creates MovieFolderName and its 8 subfolders inside SaveLocation' {
        $moviesRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString()) 'Movies'
        $null = New-Item -ItemType Directory -Path $moviesRoot -Force

        New-MovieSubFolders -MovieFolderName 'Inception (2010)' -SaveLocation $moviesRoot

        # Verify both parent movie folder and all 8 subfolders were created
        $targetMovie = Join-Path $moviesRoot 'Inception (2010)'
        Test-Path -LiteralPath $targetMovie -PathType Container | Should -BeTrue
        foreach ($folder in $script:ExpectedSubFolders) {
            Test-Path -LiteralPath (Join-Path $targetMovie $folder) -PathType Container | Should -BeTrue
        }
    }

    It 'processes multiple directories from pipeline input' {
        # Create two separate movie directories and pipe them together
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $dir1 = New-Item -ItemType Directory -Path (Join-Path $root 'MovieOne') -Force
        $dir2 = New-Item -ItemType Directory -Path (Join-Path $root 'MovieTwo') -Force

        @($dir1, $dir2) | New-MovieSubFolders

        foreach ($dir in @($dir1.FullName, $dir2.FullName)) {
            foreach ($folder in $script:ExpectedSubFolders) {
                Test-Path -LiteralPath (Join-Path $dir $folder) -PathType Container | Should -BeTrue
            }
        }
    }

    It 'supports -WhatIf without creating directories' {
        $moviesRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString()) 'Movies'
        $null = New-Item -ItemType Directory -Path $moviesRoot -Force

        New-MovieSubFolders -MovieFolderName 'DryRunMovie' -SaveLocation $moviesRoot -WhatIf

        # Confirm parent folder was not created under -WhatIf
        Test-Path -LiteralPath (Join-Path $moviesRoot 'DryRunMovie') | Should -BeFalse
    }
}
