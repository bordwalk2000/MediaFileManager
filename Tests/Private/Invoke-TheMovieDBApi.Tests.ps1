<#
.SYNOPSIS
Pester unit tests for the Invoke-TheMovieDBApi private helper function.

.DESCRIPTION
Validates URI construction, query parameter URL encoding, omission of blank or null parameters,
base URL/endpoint slash normalization, and HTTP error propagation using mocked Invoke-RestMethod calls.

.EXAMPLE
Invoke-Pester -Path .\Tests\Private\Invoke-TheMovieDBApi.Tests.ps1

Runs all unit tests for Invoke-TheMovieDBApi.

.NOTES
Author: Bradley Herbst
Uses Pester mocks to avoid live network calls to api.themoviedb.org.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Invoke-TheMovieDBApi' {
    BeforeEach {
        # Mock Invoke-RestMethod to capture the constructed URI and prevent live HTTP requests
        Mock Invoke-RestMethod {
            [PSCustomObject]@{ ok = $true; calledUri = $Uri }
        }
    }

    It 'builds a properly escaped URI with API key and query parameters' {
        # Include spaces and '+' characters to verify percent-encoding
        $result = Invoke-TheMovieDBApi -Endpoint 'search/tv' -APIKey 'my key+1' -QueryParameters @{
            query               = 'Breaking Bad'
            first_air_date_year = 2008
        }

        $result.ok | Should -BeTrue
        # Check $Uri.OriginalString because [Uri].ToString() automatically unescapes percent-encoded characters
        Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
            $Method -eq 'Get' -and
            $Uri.OriginalString -like 'https://api.themoviedb.org/3/search/tv?*' -and
            $Uri.OriginalString -match 'api_key=my%20key%2B1' -and
            $Uri.OriginalString -match 'query=Breaking%20Bad' -and
            $Uri.OriginalString -match 'first_air_date_year=2008'
        }
    }

    It 'omits null, empty, and whitespace query parameter values' {
        $null = Invoke-TheMovieDBApi -Endpoint 'search/movie' -APIKey 'secret' -QueryParameters @{
            query    = 'Inception'
            emptyVal = ''
            spaceVal = '   '
            nullVal  = $null
        }

        # Ensure empty/whitespace/null keys do not appear in the final query string
        Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
            $Uri -match 'query=Inception' -and
            $Uri -notmatch 'emptyVal' -and
            $Uri -notmatch 'spaceVal' -and
            $Uri -notmatch 'nullVal'
        }
    }

    It 'omits api_key and query delimiter when no parameters are supplied' {
        # Pass trailing and leading slashes to verify URI normalization
        $null = Invoke-TheMovieDBApi -Endpoint '/genre/movie/list' -BaseURL 'https://example.test/api/'

        Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
            $Uri -eq 'https://example.test/api/genre/movie/list'
        }
    }

    It 'propagates errors when Invoke-RestMethod fails' {
        # Simulate an HTTP failure response from TMDb
        Mock Invoke-RestMethod { throw [System.Net.Http.HttpRequestException]::new('Unauthorized') }

        { Invoke-TheMovieDBApi -Endpoint 'genre/movie/list' -APIKey 'bad' } | Should -Throw '*Unauthorized*'
    }
}
