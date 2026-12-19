<#
.SYNOPSIS
Pester unit tests for the New-MovieFolder public function.

.DESCRIPTION
Validates scanning watch directories for recently created movie folders, creating formatted
output folders with special-features subfolders, updating existing folders, filtering by
LastCreatedDaysAgo, continuing after lookup failures, and honoring -WhatIf.

.EXAMPLE
Invoke-Pester -Path .\Tests\Public\New-MovieFolder.Tests.ps1

Runs all tests for New-MovieFolder.

.NOTES
Author: Bradley Herbst
Uses mocked Get-MovieFolderName responses and Pester $TestDrive directories.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path $PSScriptRoot -Parent) 'Load-ModuleSource.ps1')
}

Describe 'New-MovieFolder' {
    BeforeEach {
        # Create isolated watch and output directories for each test
        $script:RunRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $script:WatchDir = Join-Path $script:RunRoot 'Watch'
        $script:OutputDir = Join-Path $script:RunRoot 'Output'
        $null = New-Item -ItemType Directory -Path $script:WatchDir -Force
        $null = New-Item -ItemType Directory -Path $script:OutputDir -Force
    }

    It 'creates formatted movie folder and subfolders for recent watch folders' {
        $null = New-Item -ItemType Directory -Path (Join-Path $script:WatchDir 'The Matrix') -Force

        Mock Get-MovieFolderName { 'Matrix, The (1999)' }

        $output = New-MovieFolder -WatchDirectory $script:WatchDir -OutputDirectory $script:OutputDir -TheMovieDB_API 'key'

        # Verify folder creation message, root directory, and extras subfolders
        $expectedMovieDir = Join-Path $script:OutputDir 'Matrix, The (1999)'
        $output | Should -Contain 'Created "Matrix, The (1999)" directory.'
        Test-Path -LiteralPath $expectedMovieDir -PathType Container | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $expectedMovieDir 'Featurettes') -PathType Container | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $expectedMovieDir 'Trailers') -PathType Container | Should -BeTrue
    }

    It 'adds missing subfolders when the target movie folder already exists' {
        $null = New-Item -ItemType Directory -Path (Join-Path $script:WatchDir 'Inception') -Force
        $existingMovie = Join-Path $script:OutputDir 'Inception (2010)'
        $null = New-Item -ItemType Directory -Path $existingMovie -Force

        Mock Get-MovieFolderName { 'Inception (2010)' }

        $output = New-MovieFolder -WatchDirectory $script:WatchDir -OutputDirectory $script:OutputDir -TheMovieDB_API 'key'

        # No "Created ..." line is emitted for an existing root, but missing subfolders are added
        $output | Should -BeNullOrEmpty
        Test-Path -LiteralPath (Join-Path $existingMovie 'Behind The Scenes') -PathType Container | Should -BeTrue
    }

    It 'skips watch folders older than LastCreatedDaysAgo' {
        # Mock Get-ChildItem directory objects so CreationTime filtering works reliably across OS filesystems
        $recentDir = [PSCustomObject]@{ Name = 'Recent Movie'; CreationTime = (Get-Date).AddDays(-1); PSIsContainer = $true }
        $oldDir = [PSCustomObject]@{ Name = 'Old Movie'; CreationTime = (Get-Date).AddDays(-30); PSIsContainer = $true }

        Mock Get-ChildItem { @($recentDir, $oldDir) } -ParameterFilter { $Directory -eq $true }
        Mock Get-MovieFolderName {
            param($MovieSearchString)
            "$MovieSearchString (2024)"
        }

        $null = New-MovieFolder -WatchDirectory $script:WatchDir -OutputDirectory $script:OutputDir -LastCreatedDaysAgo 7 -TheMovieDB_API 'key'

        # Only the recent folder should be queried and created
        Should -Invoke Get-MovieFolderName -Times 1 -Exactly -ParameterFilter { $MovieSearchString -eq 'Recent Movie' }
        Test-Path -LiteralPath (Join-Path $script:OutputDir 'Recent Movie (2024)') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:OutputDir 'Old Movie (2024)') | Should -BeFalse
    }

    It 'writes an error and continues when Get-MovieFolderName finds no match' {
        $null = New-Item -ItemType Directory -Path (Join-Path $script:WatchDir 'UnknownTitle') -Force
        $null = New-Item -ItemType Directory -Path (Join-Path $script:WatchDir 'KnownTitle') -Force

        # Return nothing for UnknownTitle, but a valid folder name for KnownTitle
        Mock Get-MovieFolderName {
            if ($MovieSearchString -eq 'KnownTitle') { 'KnownTitle (2022)' }
        }

        $errors = @()
        $null = New-MovieFolder -WatchDirectory $script:WatchDir -OutputDirectory $script:OutputDir -TheMovieDB_API 'key' -ErrorVariable errors -ErrorAction SilentlyContinue

        # Non-terminating error should be recorded without blocking subsequent folders
        $errors | Should -HaveCount 1
        Test-Path -LiteralPath (Join-Path $script:OutputDir 'KnownTitle (2022)') | Should -BeTrue
    }

    It 'supports -WhatIf without creating output folders' {
        $null = New-Item -ItemType Directory -Path (Join-Path $script:WatchDir 'The Matrix') -Force
        Mock Get-MovieFolderName { 'Matrix, The (1999)' }

        $null = New-MovieFolder -WatchDirectory $script:WatchDir -OutputDirectory $script:OutputDir -TheMovieDB_API 'key' -WhatIf

        Test-Path -LiteralPath (Join-Path $script:OutputDir 'Matrix, The (1999)') | Should -BeFalse
    }
}
