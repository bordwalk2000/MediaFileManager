<#
.SYNOPSIS
Pester unit tests for the Get-TheMovieDBTVShowSeasonInfo private helper function.

.DESCRIPTION
Validates that Get-TheMovieDBTVShowSeasonInfo calls the TMDb tv/<id>/season/<num> endpoint
and projects the expected season and episode properties.

.EXAMPLE
Invoke-Pester -Path .\Tests\Private\Get-TheMovieDBTVShowSeasonInfo.Tests.ps1

Runs all unit tests for Get-TheMovieDBTVShowSeasonInfo.

.NOTES
Author: Bradley Herbst
Uses mocked Invoke-TheMovieDBApi responses instead of live TMDb API requests.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Get-TheMovieDBTVShowSeasonInfo' {
    It 'fetches season details and selects expected properties' {
        # Mock TMDb season response with episode list and an extra unprojected field
        Mock Invoke-TheMovieDBApi {
            [PSCustomObject]@{
                id            = 3624
                name          = 'Season 1'
                air_date      = '2011-04-17'
                season_number = 1
                episodes      = @([PSCustomObject]@{ episode_number = 1; name = 'Winter Is Coming' })
                poster_path   = '/poster.jpg'
            }
        }

        $season = Get-TheMovieDBTVShowSeasonInfo -TVShowID 1399 -SeasonNumber 1 -APIKey 'key'

        # Verify projected season metadata and episodes array
        $season.id | Should -Be 3624
        $season.season_number | Should -Be 1
        $season.episodes | Should -HaveCount 1
        $season.PSObject.Properties.Name | Should -Not -Contain 'poster_path'

        # Verify endpoint path and API key forwarding
        Should -Invoke Invoke-TheMovieDBApi -Times 1 -Exactly -ParameterFilter {
            $Endpoint -eq 'tv/1399/season/1' -and
            $APIKey -eq 'key'
        }
    }
}
