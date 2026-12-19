<#
.SYNOPSIS
Pester integration tests for the Format-TVShow public function.

.DESCRIPTION
Exercises end-to-end TV show folder renaming, season directory creation, video and subtitle
matching/renaming/moving (including 1x02, bracketed names, subtitle folders, language tags, and
already-named files), custom -Separator/-NoSeparator/-TVShowID parameters, partial season failure
resilience, -WhatIf dry runs, and API authentication error handling.

.EXAMPLE
Invoke-Pester -Path .\Tests\Public\Format-TVShow.Tests.ps1

Runs all tests for Format-TVShow.

.NOTES
Author: Bradley Herbst
Uses mocked TMDb helper functions and Pester $TestDrive fixtures.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path $PSScriptRoot -Parent) 'Load-ModuleSource.ps1')
}

Describe 'Format-TVShow' {
    BeforeEach {
        # Create an isolated TV show folder under $TestDrive
        $script:RunRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $script:ShowDir = Join-Path $script:RunRoot 'The Test Show (2020)'
        $null = New-Item -ItemType Directory -Path $script:ShowDir -Force

        # Default TMDb mocks representing a 2-season TV show with punctuation and colons in titles
        Mock Invoke-TheMovieDBApi { [PSCustomObject]@{ genres = @() } } -ParameterFilter { $Endpoint -eq 'genre/movie/list' }
        Mock Find-TheMovieDBTVShow {
            [PSCustomObject]@{
                id             = 42
                name           = 'The Test: Show'
                first_air_date = '2020-01-15'
            }
        }
        Mock Get-TheMovieDBTVShowInfo {
            [PSCustomObject]@{
                name              = 'The Test: Show'
                first_air_date    = '2020-01-15'
                number_of_seasons = 2
                seasons           = @(
                    [PSCustomObject]@{ season_number = 1 },
                    [PSCustomObject]@{ season_number = 2 }
                )
            }
        }
        Mock Get-TheMovieDBTVShowSeasonInfo {
            switch ($SeasonNumber) {
                1 {
                    [PSCustomObject]@{
                        id            = 101
                        season_number = 1
                        episodes      = @(
                            [PSCustomObject]@{ season_number = 1; episode_number = 1; name = 'Pilot?' },
                            [PSCustomObject]@{ season_number = 1; episode_number = 2; name = '12:00: Beginning' }
                        )
                    }
                }
                2 {
                    [PSCustomObject]@{
                        id            = 102
                        season_number = 2
                        episodes      = @(
                            [PSCustomObject]@{ season_number = 2; episode_number = 1; name = 'Return' }
                        )
                    }
                }
            }
        }
    }

    It 'renames show folder, formats videos and subtitles, moves already-named files, and removes empty folders' {
        # Root video containing square-bracket quality tags
        $null = New-Item -ItemType File -Path (Join-Path $script:ShowDir 'test.show.s01e01.[1080p].mkv') -Force

        # Nested video using numeric '1x02' format inside an unsorted subfolder
        $unsortedDir = Join-Path $script:ShowDir 'Unsorted'
        $null = New-Item -ItemType Directory -Path $unsortedDir -Force
        $null = New-Item -ItemType File -Path (Join-Path $unsortedDir 'Test Show 1x02.mp4') -Force

        # Already correctly named video sitting in the root folder (must still be moved to Season 02)
        $null = New-Item -ItemType File -Path (Join-Path $script:ShowDir 'Test - Show, The S02.E01 Return.mkv') -Force

        # Subtitle folder for S01E01 with 0KB placeholder, >5KB valid file, and <5KB junk file
        $subFolder = Join-Path $script:ShowDir 'Subs' 'S01E01'
        $null = New-Item -ItemType Directory -Path $subFolder -Force
        $null = New-Item -ItemType File -Path (Join-Path $subFolder '2_English.srt') -Force
        $validSub = Join-Path $subFolder '3_English.srt'
        [IO.File]::WriteAllText($validSub, ('A' * 6000))
        $junkSub = Join-Path $subFolder '4_Junk.srt'
        [IO.File]::WriteAllText($junkSub, 'tiny')

        # Standalone subtitles with language and forced tags for S01E02
        $null = New-Item -ItemType File -Path (Join-Path $script:ShowDir 'show.s01e02.en.srt') -Force
        $null = New-Item -ItemType File -Path (Join-Path $script:ShowDir 'show.s01e02.en.forced.srt') -Force

        Format-TVShow -FolderPath $script:ShowDir -TheMovieDB_API 'fake-key'

        $expectedRoot = Join-Path $script:RunRoot 'Test - Show, The (2020)'
        $season1 = Join-Path $expectedRoot 'Season 01'
        $season2 = Join-Path $expectedRoot 'Season 02'
        $colonChar = [char]0xA789

        # Verify root folder, season folders, and formatted video paths
        Test-Path -LiteralPath $expectedRoot -PathType Container | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $season1 'Test - Show, The S01.E01 Pilot.mkv') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $season1 "Test - Show, The S01.E02 12${colonChar}00${colonChar} Beginning.mp4") | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $season2 'Test - Show, The S02.E01 Return.mkv') | Should -BeTrue

        # Subtitles use sanitized show name, preserve language tags, and keep >5KB or 0KB tracks
        Test-Path -LiteralPath (Join-Path $season1 'Test - Show, The S01.E01 Pilot.2_en.srt') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $season1 'Test - Show, The S01.E01 Pilot.3_en.2.srt') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $season1 "Test - Show, The S01.E02 12${colonChar}00${colonChar} Beginning.en.srt") | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $season1 "Test - Show, The S01.E02 12${colonChar}00${colonChar} Beginning.en.forced.srt") | Should -BeTrue

        # Emptied Unsorted folder should be removed by Remove-EmptyDirectories
        Test-Path -LiteralPath $unsortedDir | Should -BeFalse
    }

    It 'supports custom -Separator and -NoSeparator options and explicit -TVShowID' {
        $null = New-Item -ItemType File -Path (Join-Path $script:ShowDir 'ep.s01e01.mkv') -Force

        Format-TVShow -FolderPath $script:ShowDir -TheMovieDB_API 'fake-key' -TVShowID '42' -NoSeparator

        # Passing -TVShowID skips the TMDb search call
        Should -Invoke Find-TheMovieDBTVShow -Times 0
        $expectedRoot = Join-Path $script:RunRoot 'Test - Show, The (2020)'
        Test-Path -LiteralPath (Join-Path $expectedRoot 'Season 01' 'Test - Show, The S01E01 Pilot.mkv') | Should -BeTrue
    }

    It 'supports -Separator "x" when formatting episode numbers' {
        $null = New-Item -ItemType File -Path (Join-Path $script:ShowDir 'ep.s01e01.mkv') -Force

        Format-TVShow -FolderPath $script:ShowDir -TheMovieDB_API 'fake-key' -Separator 'x'

        $expectedRoot = Join-Path $script:RunRoot 'Test - Show, The (2020)'
        Test-Path -LiteralPath (Join-Path $expectedRoot 'Season 01' 'Test - Show, The S01xE01 Pilot.mkv') | Should -BeTrue
    }

    It 'warns and continues remaining seasons if one season lookup fails' {
        $null = New-Item -ItemType File -Path (Join-Path $script:ShowDir 'ep.s02e01.mkv') -Force

        # Simulate Season 1 failing with 404 while Season 2 succeeds
        Mock Get-TheMovieDBTVShowSeasonInfo {
            if ($SeasonNumber -eq 1) { throw '404 Not Found' }
            [PSCustomObject]@{
                id            = 102
                season_number = 2
                episodes      = @([PSCustomObject]@{ season_number = 2; episode_number = 1; name = 'Return' })
            }
        }

        $warnings = @()
        Format-TVShow -FolderPath $script:ShowDir -TheMovieDB_API 'fake-key' -WarningVariable warnings -WarningAction SilentlyContinue

        $warnings | Should -Not -BeNullOrEmpty
        $expectedRoot = Join-Path $script:RunRoot 'Test - Show, The (2020)'
        Test-Path -LiteralPath (Join-Path $expectedRoot 'Season 02' 'Test - Show, The S02.E01 Return.mkv') | Should -BeTrue
    }

    It 'supports -WhatIf without renaming or moving any files or folders' {
        $origFile = Join-Path $script:ShowDir 'test.show.s01e01.mkv'
        $null = New-Item -ItemType File -Path $origFile -Force

        Format-TVShow -FolderPath $script:ShowDir -TheMovieDB_API 'fake-key' -WhatIf

        # Original directory and file remain untouched under -WhatIf
        Test-Path -LiteralPath $script:ShowDir | Should -BeTrue
        Test-Path -LiteralPath $origFile | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:RunRoot 'Test - Show, The (2020)') | Should -BeFalse
    }

    It 'stops with an error when the API key fails validation' {
        # Force the initial API connectivity check to fail
        Mock Invoke-TheMovieDBApi { throw 'Unauthorized' } -ParameterFilter { $Endpoint -eq 'genre/movie/list' }

        { Format-TVShow -FolderPath $script:ShowDir -TheMovieDB_API 'bad-key' -ErrorAction Stop } | Should -Throw '*Unable to connect to API*'
    }
}
