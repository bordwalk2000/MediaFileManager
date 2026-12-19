<#
.SYNOPSIS
Creates new movie folders in specified output directory based on movie data from TheMovieDB.

.DESCRIPTION
This function scans specified watch directories for newly created folders within a defined period and uses TheMovieDB API to create properly formatted movie folder names.
It then creates these movie folders in the specified output directory, including necessary subfolders.

.PARAMETER WatchDirectory
The directories to scan for movie folders.  This parameter is mandatory and must contain valid directory paths.

.PARAMETER OutputDirectory
Path to the location where formatted movie folders will be created. This parameter is mandatory and must be a valid directory.

.PARAMETER LastCreatedDaysAgo
Skip folders whose CreationTime is older than this many days ago. The default value is 7 days.

.PARAMETER TheMovieDB_API
The API key used to authenticate with TheMovieDB API. This parameter is mandatory.

.EXAMPLE
New-MovieFolder -WatchDirectory "C:\Movies\Watch" -OutputDirectory "D:\Movies" -TheMovieDB_API "your_api_key"

This command scans the "C:\Movies\Watch" directory for newly created folders, uses TheMovieDB API to format movie folder names, and creates these folders in the "D:\Movies" directory.

.INPUTS
None. You cannot pipe objects to New-MovieFolder.

.OUTPUTS
None. Writes status messages when directories are created.

.NOTES
Author: Bradley Herbst
Created: July 26, 2024

The function uses Get-MovieFolderName and New-MovieSubFolders to create and organize movie folders.
Ensure that the API key is valid and has the necessary permissions.
#>
Function New-MovieFolder {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(
            Mandatory,
            HelpMessage = 'The directories to scan for movie folders.'
        )]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string[]]
        $WatchDirectory,

        [Parameter(
            Mandatory,
            HelpMessage = 'Path to the location where formatted movie folders will be created.'
        )]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]
        $OutputDirectory,

        [Parameter(
            HelpMessage = 'Only process folders created within this many days ago.'
        )]
        [ValidateRange(0, [int]::MaxValue)]
        [int]
        $LastCreatedDaysAgo = 7,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $TheMovieDB_API
    )

    # Resolve watch and output directories relative to PowerShell's current location ($PWD)
    $resolvedWatchDirs = @($WatchDirectory | ForEach-Object { (Resolve-Path -LiteralPath $_).ProviderPath })
    $resolvedOutputDir = (Resolve-Path -LiteralPath $OutputDirectory).ProviderPath
    $cutoffDate = (Get-Date).AddDays(-$LastCreatedDaysAgo)

    Write-Verbose "Scanning watch directories for folders created in the last $LastCreatedDaysAgo day(s)."
    Write-Debug "WatchDirs: $($resolvedWatchDirs -join ', '); OutputDir: '$resolvedOutputDir'; Cutoff: $($cutoffDate.ToString('o'))"

    # Find newly created movie folders inside the watch directories
    $movieFolderList = @(
        Get-ChildItem -LiteralPath $resolvedWatchDirs -Directory |
            Where-Object CreationTime -gt $cutoffDate
    )

    Write-Verbose "Found $($movieFolderList.Count) candidate movie folder(s) to process."

    foreach ($movie in $movieFolderList) {
        # Look up the formatted movie folder name via TMDb
        $movieSearch = $movie.Name.Trim()
        Write-Verbose "Looking up TMDb metadata for '$movieSearch'."
        $movieFolderName = Get-MovieFolderName -MovieSearchString $movieSearch -TheMovieDB_API $TheMovieDB_API

        if (-not $movieFolderName) {
            Write-Error "Unable to create movie folder for '$movieSearch'."
            continue
        }

        $newMovieFolderPath = Join-Path -Path $resolvedOutputDir -ChildPath $movieFolderName
        Write-Debug "Formatted movie folder target: '$newMovieFolderPath'"

        if (Test-Path -LiteralPath $newMovieFolderPath) {
            # Folder already exists; ensure all special features subfolders exist inside it
            Write-Verbose "Movie folder '$newMovieFolderPath' already exists; ensuring special features subfolders exist."
            New-MovieSubFolders -SaveLocation $newMovieFolderPath
        }
        else {
            # Create the new formatted movie folder and populate its special features subfolders
            if ($PSCmdlet.ShouldProcess($newMovieFolderPath, 'Create movie folder and subfolders')) {
                Write-Verbose "Creating movie folder '$newMovieFolderPath'."
                $null = New-Item -Path ([WildcardPattern]::Escape($resolvedOutputDir)) -Name $movieFolderName -ItemType Directory -ErrorAction Stop
                Write-Output "Created `"$movieFolderName`" directory."
                New-MovieSubFolders -SaveLocation $newMovieFolderPath
            }
        }
    }
}
