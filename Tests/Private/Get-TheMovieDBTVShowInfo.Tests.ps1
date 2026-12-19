<#
.SYNOPSIS
Pester unit tests for the Get-TheMovieDBTVShowInfo private helper function.

.DESCRIPTION
Validates that Get-TheMovieDBTVShowInfo calls the correct TMDb tv/<id> endpoint with BaseURL/APIKey
and projects only the expected show metadata properties.

.EXAMPLE
Invoke-Pester -Path .\Tests\Private\Get-TheMovieDBTVShowInfo.Tests.ps1

Runs all unit tests for Get-TheMovieDBTVShowInfo.

.NOTES
Author: Bradley Herbst
Uses mocked Invoke-TheMovieDBApi responses instead of live TMDb API requests.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Get-TheMovieDBTVShowInfo' {
    It 'fetches show details and selects expected properties' {
        # Mock TMDb show response containing both projected and unprojected properties
        Mock Invoke-TheMovieDBApi {
            [PSCustomObject]@{
                name              = 'Game of Thrones'
                first_air_date    = '2011-04-17'
                number_of_seasons = 8
                seasons           = @([PSCustomObject]@{ season_number = 1 })
                status            = 'Ended'
            }
        }

        $info = Get-TheMovieDBTVShowInfo -TVShowID 1399 -APIKey 'key' -BaseURL 'https://mock.local/3'

        # Verify expected metadata fields are returned and extra fields are omitted
        $info.name | Should -BeExactly 'Game of Thrones'
        $info.first_air_date | Should -BeExactly '2011-04-17'
        $info.number_of_seasons | Should -Be 8
        $info.seasons | Should -HaveCount 1
        $info.PSObject.Properties.Name | Should -Not -Contain 'status'

        # Verify endpoint path, API key, and custom BaseURL forwarding
        Should -Invoke Invoke-TheMovieDBApi -Times 1 -Exactly -ParameterFilter {
            $Endpoint -eq 'tv/1399' -and
            $APIKey -eq 'key' -and
            $BaseURL -eq 'https://mock.local/3'
        }
    }
}
