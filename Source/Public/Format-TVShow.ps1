<#
.SYNOPSIS
Renames TV Show files to a specific naming scheme and moves the files to their correct seasons folder.

.DESCRIPTION
The function calls The Movie Database (themoviedb.org) API to fetch information about the TV Show, Seasons,
and Episodes.

It takes that data and creates Season folders for every season; renames the TV Show episodes to the
specified scheme "[TV Show Name] [Season & Episode Number] [Episode Name]",
and moves the episodes and matching subtitles into the correct season folder.

After processing the files, empty folders are removed.

.PARAMETER FolderPath
Specify the path to the TV Show folder where you want the files to be processed.

.PARAMETER TheMovieDB_API
A valid themoviedb.org API token used to authenticate API calls.

.PARAMETER TVShowID
Optional TheMovieDB TV Show ID to bypass searching by folder name.

.PARAMETER Separator
Allows specifying the separator used between Season and Episode numbers (e.g. S01.E02).
Allowed characters: 'xX.-_ ' (1 character). Defaults to '.'.

.PARAMETER NoSeparator
Omits the separator between Season and Episode numbers (e.g. S01E02), overriding -Separator.

.PARAMETER BaseURL
The base URL for the TMDb API. Defaults to 'https://api.themoviedb.org/3'.

.INPUTS
None. You cannot pipe objects to Format-TVShow.

.OUTPUTS
None. Format-TVShow does not generate any output.

.EXAMPLE
Format-TVShow -FolderPath '.\Friends' -TheMovieDB_API $env:moviedbapi -Separator 'x'

Renames and organizes the Friends TV show folder using 'x' as the season/episode separator.

.NOTES
Author: Bradley Herbst
Created: February 10th, 2017

PROBLEMS: Doesn't currently handle processing two Episodes in one File.
It will rename the file to the first episode and you will need to manually fix
the name and specify the second episode.
#>
Function Format-TVShow {
    [CmdletBinding(SupportsShouldProcess)]
    param (
        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]
        $FolderPath,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $TheMovieDB_API,

        [Parameter()]
        [string]
        $TVShowID,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [ValidatePattern('^[xX\.\-_ ]$')]
        [ValidateLength(1, 1)]
        [string]
        $Separator = '.',

        [Parameter()]
        [switch]
        $NoSeparator,

        [Parameter()]
        [string]
        $BaseURL = 'https://api.themoviedb.org/3'
    )

    process {
        # Resolve against PowerShell's current location ($PWD) rather than .NET process CWD
        $resolvedFolderPath = (Resolve-Path -LiteralPath $FolderPath).ProviderPath
        Write-Verbose "Starting Format-TVShow on '$resolvedFolderPath'."

        # Verify API connection before modifying any files
        try {
            Write-Verbose 'Testing API Connection'
            $null = Invoke-TheMovieDBApi -Endpoint 'genre/movie/list' -APIKey $TheMovieDB_API -BaseURL $BaseURL
        }
        catch {
            $statusCode = $null
            if ($_.Exception.PSObject.Properties['Response'] -and $null -ne $_.Exception.Response) {
                $statusCode = $_.Exception.Response.StatusCode
            }

            Write-Debug "API StatusCode: $statusCode"
            if ($statusCode -eq 401) {
                Write-Error "Error Code: 401 Unauthorized. Unable to connect to API.`n$_" -ErrorAction Stop
            }
            else {
                $codeValue = if ($null -ne $statusCode) { [int]$statusCode } else { 'N/A' }
                Write-Error "Expected 200, got $codeValue. Unable to connect to API.`n$_" -ErrorAction Stop
            }
        }

        # Find TheMovieDB TV Show ID from the folder name if not explicitly specified
        if ([string]::IsNullOrWhiteSpace($TVShowID)) {
            $folderName = Split-Path -Path $resolvedFolderPath -Leaf

            # Extract optional '(YYYY)' release year tag to narrow the TMDb search
            $yearSearch = $null
            if ($folderName -match '\s\((\d{4})\)') {
                [int]$yearSearch = $Matches[1]
            }

            $searchString = ($folderName -replace '\s\(\d{4}\)', '').Trim()
            Write-Verbose "Searching TMDb for TV show '$searchString'$(if ($yearSearch) { " (Year: $yearSearch)" })."

            $searchParams = @{
                APIKey       = $TheMovieDB_API
                SearchString = $searchString
                BaseURL      = $BaseURL
            }
            if ($yearSearch) {
                $searchParams.Year = $yearSearch
            }

            $results = @(Find-TheMovieDBTVShow @searchParams)
            if ($results.Count -lt 1 -or -not $results[0]) {
                $errorMessage = "Unable to find results based on TV show search query: $searchString`r`n" +
                    'Either update folder name or supply TheMovieDB TV Show ID.'
                Write-Error $errorMessage -ErrorAction Stop
            }

            $TVShowID = $results[0].id
            Write-Verbose "TV Show TheMovieDB ID: $TVShowID"
        }

        # Retrieve show metadata and build the sanitized 'Show Name (Year)' folder name
        $tvShowInfo = Get-TheMovieDBTVShowInfo -TVShowID $TVShowID -APIKey $TheMovieDB_API -BaseURL $BaseURL
        $formattedTVShowName = Format-SafeFileName -Name $tvShowInfo.name -MoveLeadingArticle
        $firstAiredYear = if ($tvShowInfo.first_air_date -match '^(\d{4})') { $Matches[1] } else { $null }

        $tvShowFolderName = if ($firstAiredYear) {
            "$formattedTVShowName ($firstAiredYear)"
        }
        else {
            $formattedTVShowName
        }
        Write-Debug "TV Show Folder Name: $tvShowFolderName"

        $parentDir = Split-Path -Path $resolvedFolderPath -Parent
        $updatedFolderPath = Join-Path -Path $parentDir -ChildPath $tvShowFolderName

        # Rename the root TV show folder if its name does not match the formatted title/year
        if ((Split-Path -Path $resolvedFolderPath -Leaf) -ne $tvShowFolderName) {
            if (-not (Test-Path -LiteralPath $updatedFolderPath)) {
                if ($PSCmdlet.ShouldProcess($resolvedFolderPath, "Rename TV show folder to '$tvShowFolderName'")) {
                    Write-Verbose "Renaming TV show folder to '$tvShowFolderName'."
                    Rename-Item -LiteralPath $resolvedFolderPath -NewName $tvShowFolderName -ErrorAction Stop
                }
            }
            else {
                $errorMessage = "Folder already exists named '$updatedFolderPath'`r`n" +
                    'Please remove or rename existing folder then rerun the script.'
                Write-Error $errorMessage -ErrorAction Stop
            }
        }
        else {
            Write-Debug "TV show root folder already matches '$tvShowFolderName'."
        }

        # When running with -WhatIf, the root folder may not have been renamed yet; scan whichever exists
        $scanRootPath = if (Test-Path -LiteralPath $updatedFolderPath) { $updatedFolderPath } else { $resolvedFolderPath }
        Write-Verbose "Scanning '$scanRootPath' for video and subtitle files."

        # Supported video and subtitle file extensions
        $videoExtensions = @('.mkv', '.avi', '.mov', '.wmv', '.mp4', '.m4v', '.mpg', '.mpeg', '.flv')
        $subtitleExtensions = @('.srt', '.smi', '.ssa', '.ass', '.vtt', '.vobsub', '.pgs')

        # Scan the folder tree once upfront instead of re-traversing for every episode
        $allItems = @(Get-ChildItem -LiteralPath $scanRootPath -Recurse)
        $remainingVideoFiles = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
        $remainingSubtitleItems = [System.Collections.Generic.List[System.IO.FileSystemInfo]]::new()

        # Sort files before directories so standalone subtitle files are handled prior to subtitle directories
        foreach ($item in ($allItems | Sort-Object PSIsContainer)) {
            if (-not $item.PSIsContainer -and $item.Extension.ToLowerInvariant() -in $videoExtensions) {
                $remainingVideoFiles.Add([System.IO.FileInfo]$item)
            }
            elseif ($item.PSIsContainer -or $item.Extension.ToLowerInvariant() -in $subtitleExtensions) {
                $remainingSubtitleItems.Add($item)
            }
        }

        Write-Debug "Pre-scan indexed $($remainingVideoFiles.Count) video file(s) and $($remainingSubtitleItems.Count) subtitle item(s)."

        # Iterate through each season in chronological order
        foreach ($season in ($tvShowInfo.seasons | Sort-Object season_number)) {
            $seasonNumber = [int]$season.season_number
            $seasonFolderName = 'Season {0:D2}' -f $seasonNumber
            Write-Verbose "Processing $seasonFolderName"

            # Ensure the target Season XX folder exists
            $seasonFolderPath = Join-Path -Path $updatedFolderPath -ChildPath $seasonFolderName
            if (-not (Test-Path -LiteralPath $seasonFolderPath)) {
                if ($PSCmdlet.ShouldProcess($seasonFolderPath, 'Create season directory')) {
                    Write-Verbose "Creating season folder '$seasonFolderPath'."
                    $null = New-Item -ItemType Directory -Path $seasonFolderPath -ErrorAction Stop
                }
            }

            # Fetch episodes for this season; warn and continue if a special/unannounced season lacks API data
            try {
                $seasonInfo = Get-TheMovieDBTVShowSeasonInfo -TVShowID $TVShowID -SeasonNumber $seasonNumber -APIKey $TheMovieDB_API -BaseURL $BaseURL
            }
            catch {
                Write-Warning "Unable to retrieve info for $seasonFolderName (TVShowID $TVShowID): $_"
                continue
            }

            foreach ($episode in ($seasonInfo.episodes | Sort-Object episode_number)) {
                # Build formatted season/episode token (e.g. 'S01.E02' or 'S01E02')
                $sep = if ($NoSeparator) { '' } else { $Separator }
                $fullEpisodeNumber = ('S{0:D2}' -f [int]$episode.season_number) + $sep + ('E{0:D2}' -f [int]$episode.episode_number)
                Write-Verbose "Processing Episode $fullEpisodeNumber"

                # Sanitize episode title (preserving standalone colons with U+A789)
                $episodeTitle = Format-SafeFileName -Name $episode.name -UseUnicodeColon
                Write-Debug "Filtered Episode Title: $episodeTitle"

                $episodeBaseName = ($formattedTVShowName, $fullEpisodeNumber, $episodeTitle -join ' ').Trim()

                # Rename and move matching video files for this episode
                $matchedVideos = @(Find-FileByEpisodeNumber -FileList $remainingVideoFiles -FullEpisodeNumber $fullEpisodeNumber)
                foreach ($videoFile in $matchedVideos) {
                    Write-Verbose "Episode file found: `"$($videoFile.FullName)`""
                    $newName = $episodeBaseName + $videoFile.Extension
                    $currentFile = $videoFile

                    if ($newName -cne $videoFile.Name) {
                        Write-Verbose "Renaming `"$($videoFile.Name)`" to `"$newName`"."
                        if ($PSCmdlet.ShouldProcess($videoFile.FullName, "Rename to '$newName'")) {
                            try {
                                $currentFile = Rename-Item -LiteralPath $videoFile.FullName -NewName $newName -ErrorAction Stop -PassThru
                            }
                            catch {
                                Write-Error -Message "Unable to rename '$($videoFile.Name)' to '$newName'.`n$_"
                                continue
                            }
                        }
                    }

                    # Move into the season folder if not already located there
                    if ($currentFile.DirectoryName -ne $seasonFolderPath) {
                        if ($PSCmdlet.ShouldProcess($currentFile.FullName, "Move to '$seasonFolderPath'")) {
                            try {
                                Write-Verbose "Moving '$($currentFile.Name)' to '$seasonFolderPath'."
                                Move-Item -LiteralPath $currentFile.FullName -Destination $seasonFolderPath -ErrorAction Stop
                            }
                            catch {
                                Write-Error -Message "Unable to move '$($currentFile.FullName)' to '$seasonFolderPath'.`n$_"
                            }
                        }
                    }

                    # Remove processed video from remaining candidates so it cannot match again
                    $null = $remainingVideoFiles.Remove($videoFile)
                }

                # Rename and move matching subtitle files or episode subtitle folders
                $matchedSubtitles = @(Find-FileByEpisodeNumber -FileList $remainingSubtitleItems -FullEpisodeNumber $fullEpisodeNumber)
                foreach ($subItem in $matchedSubtitles) {
                    if ($subItem.PSIsContainer) {
                        # Subtitle folder (e.g. Subs/S01E01/): keep 0KB test files or valid (>5KB) subtitle files
                        Write-Verbose "Processing $($subItem.Name) subtitle directory"
                        $subFiles = Get-ChildItem -LiteralPath $subItem.FullName -File |
                            Where-Object { $_.Length -eq 0kb -or $_.Length -gt 5kb } |
                            Sort-Object Name

                        $subCount = 1
                        foreach ($subFile in $subFiles) {
                            # Shorten 'English' to 'en' and disambiguate multiple tracks with a numeric suffix
                            $subtitleName = ($subFile.BaseName -replace 'English', 'en') + $(if ($subCount -gt 1) { ".$subCount" })
                            $newName = ($episodeBaseName, $subtitleName -join '.') + $subFile.Extension
                            $currentSub = $subFile

                            if ($newName -cne $subFile.Name) {
                                if ($PSCmdlet.ShouldProcess($subFile.FullName, "Rename subtitle to '$newName'")) {
                                    try {
                                        $currentSub = Rename-Item -LiteralPath $subFile.FullName -NewName $newName -ErrorAction Stop -PassThru
                                        Write-Debug "Renamed Subtitle Filename: $newName"
                                    }
                                    catch {
                                        Write-Error -Message "Unable to rename subtitle '$($subFile.Name)' to '$newName'.`n$_"
                                        $subCount++
                                        continue
                                    }
                                }
                            }

                            if ($currentSub.DirectoryName -ne $seasonFolderPath) {
                                if ($PSCmdlet.ShouldProcess($currentSub.FullName, "Move subtitle to '$seasonFolderPath'")) {
                                    try {
                                        Write-Verbose "Moving subtitle '$($currentSub.Name)' to '$seasonFolderPath'."
                                        Move-Item -LiteralPath $currentSub.FullName -Destination $seasonFolderPath -ErrorAction Stop
                                    }
                                    catch {
                                        Write-Error -Message "Unable to move subtitle '$($currentSub.FullName)' to '$seasonFolderPath'.`n$_"
                                    }
                                }
                            }

                            $subCount++
                        }
                    }
                    else {
                        # Standalone subtitle file: preserve trailing language/hearing-impaired tags (e.g. .en, .en.forced)
                        $langSuffix = ''
                        if ($subItem.BaseName -match '(\.[a-z]{2,3}(?:\.(?:forced|sdh|cc))?)$') {
                            $langSuffix = $Matches[1]
                        }

                        $newName = "$episodeBaseName$langSuffix$($subItem.Extension)"
                        $currentSub = $subItem

                        if ($newName -cne $subItem.Name) {
                            if ($PSCmdlet.ShouldProcess($subItem.FullName, "Rename subtitle to '$newName'")) {
                                try {
                                    $currentSub = Rename-Item -LiteralPath $subItem.FullName -NewName $newName -ErrorAction Stop -PassThru
                                    Write-Debug "Renamed Subtitle File: $newName"
                                }
                                catch {
                                    Write-Error -Message "Unable to rename '$($subItem.Name)' to '$newName'.`n$_"
                                    continue
                                }
                            }
                        }

                        if ($currentSub.DirectoryName -ne $seasonFolderPath) {
                            if ($PSCmdlet.ShouldProcess($currentSub.FullName, "Move subtitle to '$seasonFolderPath'")) {
                                try {
                                    Write-Verbose "Moving subtitle '$($currentSub.Name)' to '$seasonFolderPath'."
                                    Move-Item -LiteralPath $currentSub.FullName -Destination $seasonFolderPath -ErrorAction Stop
                                }
                                catch {
                                    Write-Error -Message "Unable to move subtitle '$($currentSub.FullName)' to '$seasonFolderPath'.`n$_"
                                }
                            }
                        }
                    }

                    # Remove processed subtitle item from remaining candidates
                    $null = $remainingSubtitleItems.Remove($subItem)
                }
            }
        }
    }

    end {
        # Clean up empty folders left behind after moving episodes and subtitles
        if ($updatedFolderPath -and (Test-Path -LiteralPath $updatedFolderPath)) {
            Write-Verbose 'Removing Empty Folders'
            Remove-EmptyDirectories -Path $updatedFolderPath
        }
    }
}
