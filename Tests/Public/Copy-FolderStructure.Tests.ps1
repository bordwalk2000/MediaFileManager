<#
.SYNOPSIS
Pester unit tests for the Copy-FolderStructure public function.

.DESCRIPTION
Verifies directory tree mirroring with 0KB placeholder files (including root-level files and
bracketed folder/file names), preservation of original file contents, and -WhatIf support.

.EXAMPLE
Invoke-Pester -Path .\Tests\Public\Copy-FolderStructure.Tests.ps1

Runs all tests for Copy-FolderStructure.

.NOTES
Author: Bradley Herbst
Uses Pester $TestDrive for isolated temporary source and destination folders.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path $PSScriptRoot -Parent) 'Load-ModuleSource.ps1')
}

Describe 'Copy-FolderStructure' {
    It 'mirrors folders and creates 0KB placeholder files including bracketed names' {
        # Create isolated source and destination roots under $TestDrive
        $runRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $sourceRoot = Join-Path $runRoot 'Source' 'Warehouse 13 (2009)'
        $destRoot = Join-Path $runRoot 'Dest'
        $null = New-Item -ItemType Directory -Path (Join-Path $sourceRoot 'Season 01 [1080p]') -Force
        $null = New-Item -ItemType Directory -Path $destRoot -Force

        # Create root-level file and nested bracketed file with real content
        $rootReadme = Join-Path $sourceRoot '00-notes.txt'
        $epFile = Join-Path $sourceRoot 'Season 01 [1080p]' 'Warehouse.13.S01E01.[x264].mkv'
        Set-Content -LiteralPath $rootReadme -Value 'Source note content'
        Set-Content -LiteralPath $epFile -Value 'Simulated video payload'

        # Execute folder mirroring
        $output = Copy-FolderStructure -SourceFolder $sourceRoot -DestinationFolder $destRoot

        $copiedRoot = Join-Path $destRoot 'Warehouse 13 (2009)'
        $copiedReadme = Join-Path $copiedRoot '00-notes.txt'
        $copiedEp = Join-Path $copiedRoot 'Season 01 [1080p]' 'Warehouse.13.S01E01.[x264].mkv'

        # Verify expected summary output and mirrored paths
        $output | Should -BeExactly "Copy folder created at $copiedRoot"
        Test-Path -LiteralPath $copiedRoot -PathType Container | Should -BeTrue
        Test-Path -LiteralPath $copiedReadme -PathType Leaf | Should -BeTrue
        Test-Path -LiteralPath $copiedEp -PathType Leaf | Should -BeTrue

        # Copied placeholders must be 0 bytes while original source files remain untouched
        (Get-Item -LiteralPath $copiedReadme).Length | Should -Be 0
        (Get-Item -LiteralPath $copiedEp).Length | Should -Be 0
        (Get-Item -LiteralPath $epFile).Length | Should -BeGreaterThan 0
    }

    It 'supports -WhatIf without creating destination files or folders' {
        $runRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $sourceRoot = Join-Path $runRoot 'Source' 'MyShow'
        $destRoot = Join-Path $runRoot 'Dest'
        $null = New-Item -ItemType Directory -Path $sourceRoot -Force
        $null = New-Item -ItemType Directory -Path $destRoot -Force
        Set-Content -LiteralPath (Join-Path $sourceRoot 'S01E01.mkv') -Value 'data'

        # Run with -WhatIf and confirm nothing is created in the destination
        $null = Copy-FolderStructure -SourceFolder $sourceRoot -DestinationFolder $destRoot -WhatIf

        Test-Path -LiteralPath (Join-Path $destRoot 'MyShow') | Should -BeFalse
    }
}
