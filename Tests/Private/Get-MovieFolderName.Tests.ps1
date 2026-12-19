<#
.SYNOPSIS
Pester unit tests for the Get-MovieFolderName private helper function.

.DESCRIPTION
Validates movie folder name formatting, release year handling (including missing or blank dates),
BaseURL forwarding, empty search handling, and multi-item pipeline processing.

.EXAMPLE
Invoke-Pester -Path .\Tests\Private\Get-MovieFolderName.Tests.ps1

Runs all unit tests for Get-MovieFolderName.

.NOTES
Author: Bradley Herbst
Uses mocked Find-TheMovieDBMovie responses instead of live TMDb API requests.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Get-MovieFolderName' {
    It 'formats "<Title>" (<ReleaseDate>) into "<Expected>"' -ForEach @(
        # Standard titles with articles, colons, punctuation, and missing release dates
        @{ Title = 'The Matrix'; ReleaseDate = '1999-03-31'; Expected = 'Matrix, The (1999)' }
        @{ Title = 'Star Wars: A New Hope'; ReleaseDate = '1977-05-25'; Expected = 'Star Wars - A New Hope (1977)' }
        @{ Title = 'A Bug''s Life?'; ReleaseDate = '1998-11-25'; Expected = 'Bug''s Life, A (1998)' }
        @{ Title = 'Upcoming Untitled: Project'; ReleaseDate = ''; Expected = 'Upcoming Untitled - Project' }
        @{ Title = 'No Date Movie'; ReleaseDate = $null; Expected = 'No Date Movie' }
    ) {
        # Mock TMDb movie search for the current test case
        Mock Find-TheMovieDBMovie {
            [PSCustomObject]@{
                id           = 1
                title        = $Title
                release_date = $ReleaseDate
            }
        }

        $result = Get-MovieFolderName -MovieSearchString $Title -TheMovieDB_API 'key' -BaseURL 'https://mock.local/3'
        $result | Should -BeExactly $Expected

        # Verify custom BaseURL is forwarded to Find-TheMovieDBMovie
        Should -Invoke Find-TheMovieDBMovie -Times 1 -Exactly -ParameterFilter {
            $BaseURL -eq 'https://mock.local/3'
        }
    }

    It 'processes all movies from pipeline input without returning early' {
        # Return distinct movie objects for each pipelined title
        Mock Find-TheMovieDBMovie {
            switch ($SearchString) {
                'The Godfather' { [PSCustomObject]@{ id = 238; title = 'The Godfather'; release_date = '1972-03-14' } }
                'Inception' { [PSCustomObject]@{ id = 27205; title = 'Inception'; release_date = '2010-07-15' } }
            }
        }

        $results = @('The Godfather', 'Inception' | Get-MovieFolderName -TheMovieDB_API 'key')

        $results | Should -HaveCount 2
        $results[0] | Should -BeExactly 'Godfather, The (1972)'
        $results[1] | Should -BeExactly 'Inception (2010)'
    }

    It 'returns nothing when TMDb finds no matching movie' {
        # Simulate an empty TMDb search result
        Mock Find-TheMovieDBMovie { $null }

        $result = Get-MovieFolderName -MovieSearchString 'Nonexistent Movie 9999' -TheMovieDB_API 'key'
        $result | Should -BeNullOrEmpty
    }
}
