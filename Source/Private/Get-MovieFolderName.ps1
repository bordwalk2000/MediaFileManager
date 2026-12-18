<#
.SYNOPSIS
Formats movie titles into valid folder names based on TheMovieDB API search results.

.DESCRIPTION
This function takes a movie title (or titles) as input, searches for the movie(s) on TheMovieDB, and formats the
titles into valid folder names. The function handles common issues such as moving articles ("The", "A", "An")
to the end of the title, removing unsupported characters for file names, and appending the release year.

.PARAMETER MovieSearchString
The movie title(s) to search for. This parameter is mandatory and can be provided via the pipeline or by property name.

.PARAMETER TheMovieDB_API
The API key used to authenticate with TheMovieDB API. This parameter is mandatory.

.PARAMETER BaseURL
The base URL for TheMovieDB API. The default value is "https://api.themoviedb.org/3".

.EXAMPLE
Get-MovieFolderName -MovieSearchString "The Matrix" -TheMovieDB_API "your_api_key"
This command formats the movie title "The Matrix" into a valid folder name using TheMovieDB API.

.EXAMPLE
"The Godfather", "Inception" | Get-MovieFolderName -TheMovieDB_API "your_api_key"
This command formats multiple movie titles into valid folder names using TheMovieDB API.

.INPUTS
[string[]] $MovieSearchString
[string] $TheMovieDB_API
[string] $BaseURL

.OUTPUTS
System.String
Returns a formatted string for the movie folder name.

.NOTES
Author: Bradley Herbst
Created: July 26, 2024

The function relies on the Find-TheMovieDBMovie function to query TheMovieDB API.
Ensure that the API key is valid and has the necessary permissions.
#>
Function Get-MovieFolderName {
    [CmdletBinding()]
    [OutputType([string])]
    param (
        [Parameter(
            Mandatory,
            Position = 0,
            ValueFromPipeline,
            ValueFromPipelineByPropertyName
        )]
        [Alias('Name')]
        [string[]]
        $MovieSearchString,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $TheMovieDB_API,

        [Parameter()]
        [string]
        $BaseURL = 'https://api.themoviedb.org/3'
    )

    process {
        foreach ($movie in $MovieSearchString) {
            # Query TMDb for the best-matching movie result
            $queryResults = Find-TheMovieDBMovie -SearchString $movie -APIKey $TheMovieDB_API -BaseURL $BaseURL | Select-Object -First 1

            # Skip this title if TMDb returned no match
            if (-not $queryResults) {
                Write-Verbose "No movie results found for '$movie'."
                continue
            }

            # Sanitize title and move leading articles ('The', 'A', 'An') to the end
            $formattedMovieTitle = Format-SafeFileName -Name $queryResults.title -MoveLeadingArticle

            # Append release year in parentheses when TMDb provides a valid release_date
            [datetime]$releaseDate = [datetime]::MinValue
            if (-not [string]::IsNullOrWhiteSpace($queryResults.release_date) -and [datetime]::TryParse($queryResults.release_date, [ref]$releaseDate)) {
                "$formattedMovieTitle ($($releaseDate.Year))"
            }
            else {
                $formattedMovieTitle
            }
        }
    }
}
