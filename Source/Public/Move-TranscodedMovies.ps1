<#
.SYNOPSIS
Moves transcoded movie folders to the appropriate Movies directory.

.DESCRIPTION
This function moves transcoded movie folders to the Movies directory located on fixed volumes.
It ensures that only folders with files that haven't been modified in the last specified hours
are moved. Empty folders are removed during the process.

.PARAMETER TranscodedFolder
Specifies the path to the location of transcoded movie folders ready to be moved.

.PARAMETER MovieDirectoryLocations
Specifies the path to the locations of destination movie directories (e.g. folders containing A-C, 0-9).

.PARAMETER HoursLastWrite
Specifies the number of hours to skip folders that have LastWriteTime set to less than this many
hours ago. Default is 20 hours.

.EXAMPLE
PS> Move-TranscodedMovies -TranscodedFolder "C:\TranscodedMovies"

Moves transcoded movie folders from the specified path to the appropriate Movies directory,
considering the default HoursLastWrite of 20.

.EXAMPLE
PS> Move-TranscodedMovies -TranscodedFolder "C:\TranscodedMovies" -HoursLastWrite 12

Moves transcoded movie folders from the specified path to the appropriate Movies directory,
considering only folders with files that haven't been modified in the last 12 hours.

.NOTES
Author: Bradley Herbst
Created: Oct 13, 2021
#>
Function Move-TranscodedMovies {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute(
        'PSUseSingularNouns',
        '',
        Justification = 'Preserves existing exported cmdlet name for backward compatibility.'
    )]
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(
            Mandatory,
            Position = 0,
            HelpMessage = 'Path to the location of transcoded movie folders ready to be moved.'
        )]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]
        $TranscodedFolder,

        [Parameter(
            HelpMessage = 'The directory path that contains the movie letter directories (ex. A-C, 0-9).'
        )]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string[]]
        $MovieDirectoryLocations,

        [Parameter(
            HelpMessage = 'Skip folders that have LastWriteTime less than this many hours ago.'
        )]
        [ValidateRange(0, [int]::MaxValue)]
        [int]
        $HoursLastWrite = 20
    )

    # Resolve source folder relative to PowerShell's current location ($PWD)
    $resolvedTranscodedFolder = (Resolve-Path -LiteralPath $TranscodedFolder).ProviderPath
    Write-Verbose "Scanning transcoded folder '$resolvedTranscodedFolder' (idle cutoff: $HoursLastWrite hours)."

    # On Windows, check fixed volumes for a root "Movies" folder when not explicitly supplied
    if (-not $MovieDirectoryLocations -and $IsWindows) {
        Write-Verbose 'Searching fixed Windows volumes for root Movies directories.'
        $MovieDirectoryLocations = @(
            Get-Volume |
                Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter -and (Test-Path -LiteralPath "$($_.DriveLetter):\Movies") } |
                ForEach-Object { "$($_.DriveLetter):\Movies" }
        )
    }

    # Abort cleanly if no destination library directories were provided or discovered
    if (-not $MovieDirectoryLocations -or $MovieDirectoryLocations.Count -eq 0) {
        Write-Error -Message '$MovieDirectoryLocations was not specified and could not be auto-discovered.' -ErrorAction Stop
    }

    Write-Debug "Destination movie roots: $($MovieDirectoryLocations -join ', ')"

    # Inspect letter-range folders (e.g. A-C, 0-9) in each Movies directory and capture ASCII bounds
    $movieFolders = Get-ChildItem -LiteralPath $MovieDirectoryLocations -Directory |
        Where-Object Name -Match '^[A-Za-z0-9]-[A-Za-z0-9]$' |
        Sort-Object FullName |
        Select-Object -Unique `
            @{ label = 'Name'; Expression = { $_.Name.ToUpper() } },
            FullName,
            @{ label = 'MinASCII'; Expression = { [int][char]$_.Name.ToUpper()[0] } },
            @{ label = 'MaxASCII'; Expression = { [int][char]$_.Name.ToUpper()[2] } }

    Write-Debug "Found movie destination folders:`n$($movieFolders | Out-String)"

    # Calculate cutoff timestamp to avoid moving movies currently being written/transcoded
    $cutoffTime = (Get-Date).AddHours(-$HoursLastWrite)
    Write-Debug "Idle LastWriteTime cutoff: $($cutoffTime.ToString('o'))"

    # Select non-empty folders whose files have all been idle for at least $HoursLastWrite hours
    $transcoded = @(
        Get-ChildItem -LiteralPath $resolvedTranscodedFolder -Directory |
            Sort-Object FullName |
            Where-Object {
                $files = @(Get-ChildItem -LiteralPath $_.FullName -File -Recurse)
                $files.Count -gt 0 -and
                $null -eq ($files | Where-Object { $_.LastWriteTime -gt $cutoffTime } | Select-Object -First 1)
            }
    )

    Write-Verbose "Found $($transcoded.Count) idle movie folder(s) ready to move."
    Write-Debug "$($transcoded.Count) movies found to move.`n$($transcoded.Name | Out-String)"

    foreach ($movie in $transcoded) {
        Write-Verbose "Processing $($movie.Name)"

        # Clean up any empty subdirectories inside the movie folder before moving it
        Write-Verbose 'Removing Empty Folders'
        Remove-EmptyDirectories -Path $movie.FullName

        # Match the first character of the movie folder name against each destination ASCII range
        $firstCharAscii = [int][char]$movie.Name.ToUpper()[0]
        Write-Debug "Matching '$($movie.Name)' (leading char ASCII: $firstCharAscii) against $($movieFolders.Count) range folder(s)."
        $matchedDestination = $false

        foreach ($directory in $movieFolders) {
            if ($firstCharAscii -ge $directory.MinASCII -and $firstCharAscii -le $directory.MaxASCII) {
                Write-Verbose "Moving $($movie.Name) to $($directory.FullName)"
                if ($PSCmdlet.ShouldProcess($movie.FullName, "Move movie folder to '$($directory.FullName)'")) {
                    Move-Item -LiteralPath $movie.FullName -Destination $directory.FullName -ErrorAction Continue
                }
                $matchedDestination = $true
                # Stop checking other ranges once moved
                break
            }
        }

        if (-not $matchedDestination) {
            Write-Warning "No matching letter-range folder found for '$($movie.Name)'."
        }
    }
}
