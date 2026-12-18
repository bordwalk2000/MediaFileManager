<#
.SYNOPSIS
Sends a GET request to The Movie Database (TMDb) v3 API.

.DESCRIPTION
Centralizes TMDb API requests, safely builds query parameters without leaking empty 
optional parameters, and returns the parsed JSON response.

.PARAMETER Endpoint
The relative TMDb API endpoint path (for example, 'search/tv' or 'tv/1399').

.PARAMETER APIKey
The TMDb API key used to authenticate the request.

.PARAMETER QueryParameters
Optional hashtable of additional query string parameters. Null or empty values are omitted.

.PARAMETER BaseURL
The base URL for the TMDb API. Defaults to 'https://api.themoviedb.org/3'.

.EXAMPLE
Invoke-TheMovieDBApi -Endpoint 'search/tv' -APIKey $env:moviedbapi -QueryParameters @{ query = 'Friends' }

Searches TMDb for TV shows matching 'Friends' and returns the parsed JSON response object.

.NOTES
Central helper used by all Find-TheMovieDB* and Get-TheMovieDB* private functions.
#>
Function Invoke-TheMovieDBApi {
    [CmdletBinding()]
    [OutputType([PSObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Endpoint,

        [Parameter()]
        [string]
        $APIKey,

        [Parameter()]
        [hashtable]
        $QueryParameters = @{},

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]
        $BaseURL = 'https://api.themoviedb.org/3'
    )

    # Collect URL-encoded query string key/value pairs
    $queryParts = [System.Collections.Generic.List[string]]::new()

    # Append API key when provided
    if (-not [string]::IsNullOrWhiteSpace($APIKey)) {
        $queryParts.Add("api_key=$([uri]::EscapeDataString($APIKey))")
    }

    # Append only non-empty optional query parameters so unset ints (e.g. 0) or nulls are skipped
    foreach ($key in $QueryParameters.Keys) {
        $value = $QueryParameters[$key]
        if ($null -ne $value -and -not [string]::IsNullOrWhiteSpace("$value")) {
            $queryParts.Add("$([uri]::EscapeDataString($key))=$([uri]::EscapeDataString("$value"))")
        }
    }

    # Normalize slashes between base URL and endpoint before building the final URI
    $trimmedBase = $BaseURL.TrimEnd('/')
    $trimmedEndpoint = $Endpoint.TrimStart('/')
    $uri = if ($queryParts.Count -gt 0) {
        "$trimmedBase/$trimmedEndpoint`?$($queryParts -join '&')"
    }
    else {
        "$trimmedBase/$trimmedEndpoint"
    }

    # Log only the endpoint name to avoid exposing the API key in verbose output
    Write-Verbose "Calling TMDb endpoint '$trimmedEndpoint'"
    Invoke-RestMethod -Uri $uri -Method Get -ErrorAction Stop
}
