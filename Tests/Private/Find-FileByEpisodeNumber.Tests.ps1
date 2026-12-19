<#
.SYNOPSIS
Pester unit tests for the Find-FileByEpisodeNumber private helper function.

.DESCRIPTION
Tests episode matching across SxxEyy formats (with various separators), numeric separator formats
(such as 1x02 and 01-02), parent-folder season fallbacks, non-matching false-positive guards,
multi-file episode matches, and invalid episode token warnings.

.EXAMPLE
Invoke-Pester -Path .\Tests\Private\Find-FileByEpisodeNumber.Tests.ps1

Runs all unit tests for Find-FileByEpisodeNumber.

.NOTES
Author: Bradley Herbst
Uses Pester $TestDrive for isolated temporary file fixtures.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Find-FileByEpisodeNumber' {
    It 'matches "<RelativePath>" for episode "<EpisodeToken>" -> ShouldMatch=<ShouldMatch>' -ForEach @(
        # Standard SxxEyy patterns with '.', '-', '_', 'x', space, and 3-digit episodes
        @{ RelativePath = 'Show.S01E02.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $true }
        @{ RelativePath = 'show.s01.e02.1080p.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $true }
        @{ RelativePath = 'Show - S01-E02 - Title.mkv'; EpisodeToken = 'S01xE02'; ShouldMatch = $true }
        @{ RelativePath = 'Show_S01_E02.mp4'; EpisodeToken = 'S01E02'; ShouldMatch = $true }
        @{ RelativePath = 'Show S01xE02 [x264].mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $true }
        @{ RelativePath = 'Show S02E105.mkv'; EpisodeToken = 'S02.E105'; ShouldMatch = $true }
        # Separator patterns without S/E labels (1x02, 01-02)
        @{ RelativePath = 'Show 1x02 Title.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $true }
        @{ RelativePath = 'Show.1x02.mkv'; EpisodeToken = 'S01E02'; ShouldMatch = $true }
        @{ RelativePath = '01-02 Pilot.mkv'; EpisodeToken = 'S01-E02'; ShouldMatch = $true }
        # Parent-folder season fallback patterns
        @{ RelativePath = 'Season 01/02 - Episode Two.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $true }
        @{ RelativePath = 'Season 1/Episode 02.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $true }
        @{ RelativePath = 'S01/02.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $true }
        # Negative cases and false-positive guards (show names with numbers, codec tags)
        @{ RelativePath = 'Show.S02E02.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $false }
        @{ RelativePath = 'Show.S01E03.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $false }
        @{ RelativePath = 'Stargate SG-1 (1997)/02.mkv'; EpisodeToken = 'S01.E02'; ShouldMatch = $false }
        @{ RelativePath = 'Show.720p.x264.mkv'; EpisodeToken = 'S07.E20'; ShouldMatch = $false }
    ) {
        # Create an isolated temporary file fixture for the current case
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $fullPath = Join-Path $root $RelativePath
        $null = New-Item -ItemType File -Path $fullPath -Force
        $fileObj = Get-Item -LiteralPath $fullPath

        $matched = @(Find-FileByEpisodeNumber -FileList @($fileObj) -FullEpisodeNumber $EpisodeToken)

        if ($ShouldMatch) {
            $matched | Should -HaveCount 1
            $matched[0].FullName | Should -BeExactly $fileObj.FullName
        }
        else {
            $matched | Should -HaveCount 0
        }
    }

    It 'returns all matching files when multiple files exist for the same episode' {
        # Create two subtitle tracks for S01E02 plus an unrelated S01E03 file
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $subEn = New-Item -ItemType File -Path (Join-Path $root 'Show.S01E02.en.srt') -Force
        $subEs = New-Item -ItemType File -Path (Join-Path $root 'Show.S01E02.es.srt') -Force
        $other = New-Item -ItemType File -Path (Join-Path $root 'Show.S01E03.en.srt') -Force

        $matched = @(Find-FileByEpisodeNumber -FileList @($subEn, $subEs, $other) -FullEpisodeNumber 'S01.E02')

        # Ensure both S01E02 files are returned without stopping on the first match
        $matched | Should -HaveCount 2
        $matched.Name | Should -Contain 'Show.S01E02.en.srt'
        $matched.Name | Should -Contain 'Show.S01E02.es.srt'
    }

    It 'warns and returns nothing for an invalid FullEpisodeNumber token' {
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $file = New-Item -ItemType File -Path (Join-Path $root 'Show.S01E01.mkv') -Force

        $matched = @(Find-FileByEpisodeNumber -FileList @($file) -FullEpisodeNumber 'InvalidToken' -WarningVariable warnings -WarningAction SilentlyContinue)

        $matched | Should -HaveCount 0
        $warnings | Should -Not -BeNullOrEmpty
    }
}
