<#
.SYNOPSIS
Pester unit tests for the Find-TheMovieDBMovie private helper function.

.DESCRIPTION
Validates movie search queries against Invoke-TheMovieDBApi, property projection,
and result limiting via -ResultsCounts.

.EXAMPLE
Invoke-Pester -Path .\Tests\Private\Find-TheMovieDBMovie.Tests.ps1

Runs all unit tests for Find-TheMovieDBMovie.

.NOTES
Author: Bradley Herbst
Uses mocked Invoke-TheMovieDBApi responses instead of live TMDb API requests.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Find-TheMovieDBMovie' {
    BeforeEach {
        # Return two sample TMDb movie results with an extra unprojected field to test Select-Object filtering
        Mock Invoke-TheMovieDBApi {
            [PSCustomObject]@{
                results = @(
                    [PSCustomObject]@{ id = 603; title = 'The Matrix'; release_date = '1999-03-31'; overview = 'Simulation'; popularity = 99 },
                    [PSCustomObject]@{ id = 604; title = 'The Matrix Reloaded'; release_date = '2003-05-15'; overview = 'Sequel'; popularity = 80 }
                )
            }
        }
    }

    It 'returns top movie match by default with projected properties' {
        $result = Find-TheMovieDBMovie -SearchString 'The Matrix' -APIKey 'key'

        # Verify default top-1 return and projected fields only
        $result.id | Should -Be 603
        $result.title | Should -BeExactly 'The Matrix'
        $result.release_date | Should -BeExactly '1999-03-31'
        $result.PSObject.Properties.Name | Should -Not -Contain 'popularity'

        # Confirm expected TMDb movie search endpoint and query
        Should -Invoke Invoke-TheMovieDBApi -Times 1 -Exactly -ParameterFilter {
            $Endpoint -eq 'search/movie' -and
            $QueryParameters.query -eq 'The Matrix'
        }
    }

    It 'returns multiple results when -ResultsCounts is greater than 1' {
        $results = @(Find-TheMovieDBMovie -SearchString 'Matrix' -APIKey 'key' -ResultsCounts 2)

        $results | Should -HaveCount 2
        $results[1].id | Should -Be 604
    }
}
