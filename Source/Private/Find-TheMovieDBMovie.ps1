<#
.SYNOPSIS
Searches for movie IDs on The Movie Database (TMDb) based on a search string.

.DESCRIPTION
This function calls the TMDb API to search for movies based on a provided search string.
It returns the ID, title, release date, and overview of the top results.

.PARAMETER SearchString
The search string used to find movies. This parameter is mandatory.

.PARAMETER APIKey
The API key used to authenticate with the TMDb API. This parameter is optional if the API key is provided in another way.

.PARAMETER ResultsCounts
The number of top results to return. The default value is 1. This parameter is optional.

.PARAMETER BaseURL
The base URL for the TMDb API. The default value is "https://api.themoviedb.org/3". This parameter is optional.

.EXAMPLE
Find-TheMovieDBMovie -SearchString "The Matrix" -APIKey "your_api_key" -ResultsCounts 1

This command searches for the movie "The Matrix" and returns the top result.

.NOTES
Author: Bradley Herbst
Created: July 26, 2024

Ensure you have a valid TheMovieDB API key to use this function.
#>
Function Find-TheMovieDBMovie {
    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [string]
        $SearchString,

        [Parameter()]
        [string]
        $APIKey,

        [Parameter()]
        [ValidateRange(1, [int]::MaxValue)]
        [int]
        $ResultsCounts = 1,

        [Parameter()]
        [string]
        $BaseURL = 'https://api.themoviedb.org/3'
    )

    # Build query hashtable for the movie search endpoint
    $queryParams = @{
        query = $SearchString
    }

    # Query TMDb movie search API and return the requested number of top matches
    $apiData = Invoke-TheMovieDBApi -Endpoint 'search/movie' -APIKey $APIKey -QueryParameters $queryParams -BaseURL $BaseURL

    $apiData.results | Select-Object -First $ResultsCounts id, title, release_date, overview
}
