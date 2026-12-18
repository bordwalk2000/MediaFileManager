<#
.SYNOPSIS
Retrieves detailed information about a specific TV show from TheMovieDatabase (TMDb).

.DESCRIPTION
This function calls the TheMovieDatabase API to fetch detailed information about a specific TV show, 
including the show's name, first air date, number of seasons, and season details.

.PARAMETER TVShowID
The unique ID of the TV show for which information is being retrieved. This parameter is mandatory.

.PARAMETER APIKey
The API key used to authenticate with TheMovieDatabase API. This parameter is optional if the API key is provided in another way.

.PARAMETER BaseURL
The base URL for the TheMovieDatabase API. The default value is "https://api.themoviedb.org/3". This parameter is optional.

.EXAMPLE
Get-TheMovieDBTVShowInfo -TVShowID 1399 -APIKey "your_api_key"

This command retrieves detailed information about the TV show with ID 1399.

.NOTES
Author: Bradley Herbst
Created: February 10th, 2017

Ensure you have a valid TheMovieDB API key to use this function.
#>
Function Get-TheMovieDBTVShowInfo {
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [int]
        $TVShowID,

        [Parameter()]
        [string]
        $APIKey,

        [Parameter()]
        [string]
        $BaseURL = 'https://api.themoviedb.org/3'
    )

    # Fetch full TV show metadata from TMDb and project the needed properties
    $apiData = Invoke-TheMovieDBApi -Endpoint "tv/$TVShowID" -APIKey $APIKey -BaseURL $BaseURL

    $apiData | Select-Object name, first_air_date, number_of_seasons, seasons
}
