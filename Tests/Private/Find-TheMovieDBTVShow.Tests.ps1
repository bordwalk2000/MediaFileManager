<#
.SYNOPSIS
Pester unit tests for the Find-TheMovieDBTVShow private helper function.

.DESCRIPTION
Validates TV show search queries against Invoke-TheMovieDBApi, including omitting first_air_date_year
when -Year is not supplied, filtering by -Year when provided, and limiting results with -ResultsCounts.

.EXAMPLE
Invoke-Pester -Path .\Tests\Private\Find-TheMovieDBTVShow.Tests.ps1

Runs all unit tests for Find-TheMovieDBTVShow.

.NOTES
Author: Bradley Herbst
Uses mocked Invoke-TheMovieDBApi responses instead of live TMDb API requests.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Find-TheMovieDBTVShow' {
    BeforeEach {
        # Return two sample TMDb TV results with an extra unprojected field to test Select-Object filtering
        Mock Invoke-TheMovieDBApi {
            [PSCustomObject]@{
                results = @(
                    [PSCustomObject]@{ id = 1396; name = 'Breaking Bad'; first_air_date = '2008-01-20'; overview = 'Chemistry teacher'; extra = 'ignored' },
                    [PSCustomObject]@{ id = 60059; name = 'Better Call Saul'; first_air_date = '2015-02-08'; overview = 'Lawyer'; extra = 'ignored' }
                )
            }
        }
    }

    It 'searches without first_air_date_year when -Year is omitted' {
        $result = Find-TheMovieDBTVShow -SearchString 'Breaking Bad' -APIKey 'key'

        # Verify default result count (1) and projected properties
        $result.id | Should -Be 1396
        $result.name | Should -BeExactly 'Breaking Bad'
        $result.PSObject.Properties.Name | Should -Not -Contain 'extra'

        # Verify first_air_date_year=0 is NOT sent when -Year is omitted
        Should -Invoke Invoke-TheMovieDBApi -Times 1 -Exactly -ParameterFilter {
            $Endpoint -eq 'search/tv' -and
            $QueryParameters.query -eq 'Breaking Bad' -and
            -not $QueryParameters.ContainsKey('first_air_date_year')
        }
    }

    It 'includes first_air_date_year when -Year is specified' {
        $null = Find-TheMovieDBTVShow -SearchString 'Breaking Bad' -APIKey 'key' -Year 2008

        # Confirm the year filter is forwarded to the API helper
        Should -Invoke Invoke-TheMovieDBApi -Times 1 -Exactly -ParameterFilter {
            $QueryParameters.first_air_date_year -eq 2008
        }
    }

    It 'returns the requested number of results via -ResultsCounts' {
        $results = @(Find-TheMovieDBTVShow -SearchString 'Breaking' -APIKey 'key' -ResultsCounts 2)

        $results | Should -HaveCount 2
        $results[1].id | Should -Be 60059
    }
}
