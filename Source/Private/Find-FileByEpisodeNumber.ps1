<#
.SYNOPSIS
Finds files or directories in a list that match a target Season and Episode number.

.DESCRIPTION
Matches items against standard SxxEyy / Sxx.Eyy patterns, separator-based 1x01 patterns, 
or parent-folder season + filename episode fallback patterns.

.PARAMETER FileList
The list of FileInfo or DirectoryInfo objects to search.

.PARAMETER FullEpisodeNumber
The formatted season and episode string (e.g., 'S01.E02' or 'S01E02').

.EXAMPLE
Find-FileByEpisodeNumber -FileList $videoFiles -FullEpisodeNumber 'S01.E02'

Returns all FileInfo/DirectoryInfo items in $videoFiles matching Season 1, Episode 2.

.NOTES
Author: Bradley Herbst
Used by Format-TVShow to match both video files and subtitle files/folders.
#>
Function Find-FileByEpisodeNumber {
    [CmdletBinding()]
    [OutputType([System.IO.FileSystemInfo])]
    param (
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        $FileList,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $FullEpisodeNumber
    )

    Write-Verbose 'Starting Find-FileByEpisodeNumber function'
    Write-Debug "Checking for Episode $FullEpisodeNumber"

    # Extract integer season and episode numbers regardless of separator style (e.g. S01.E02, S01E02, S01xE02)
    if ($FullEpisodeNumber -notmatch '[sS](\d+).*?[eE](\d+)') {
        Write-Warning "Invalid FullEpisodeNumber format '$FullEpisodeNumber'. Expected pattern like 'S01.E02' or 'S01E02'."
        return
    }

    $targetSeason = [int]$Matches[1]
    $targetEpisode = [int]$Matches[2]

    foreach ($file in $FileList) {
        if ($null -eq $file) { continue }
        Write-Debug "Checking File: $($file.FullName)"

        # 1. Standard SxxEyy / Sxx.Eyy / Sxx-Eyy / Sxx_Eyy / Sxx Eyy / SxxxEyyy
        if ($file.Name -match '[sS](\d{1,3})[xX\.\-_ ]?[eE](\d{1,3})') {
            $foundSeason = [int]$Matches[1]
            $foundEpisode = [int]$Matches[2]

            if ($foundSeason -eq $targetSeason -and $foundEpisode -eq $targetEpisode) {
                Write-Debug "File Found (S/E pattern): $($file.Name)"
                $file
            }
            # Explicit S/E marker already present; do not fall through to weaker heuristics
            continue
        }

        # 2. Separator format without S/E prefix (e.g. '1x01', 'Show.1x01.mkv', '01-02')
        if ($file.Name -match '(?:^|[\s\.\-_])(\d{1,2})[-x\.](\d{1,3})(?:[\s\.\-_]|$)') {
            $foundSeason = [int]$Matches[1]
            $foundEpisode = [int]$Matches[2]

            if ($foundSeason -eq $targetSeason -and $foundEpisode -eq $targetEpisode) {
                Write-Debug "File Found (numeric separator pattern): $($file.Name)"
                $file
                continue
            }
        }

        # 3. Fallback: derive season from parent folder (e.g. 'Season 01' / 'S01') and episode number from filename
        $parentDirName = if ($file -is [System.IO.FileInfo] -and $file.Directory) {
            $file.Directory.Name
        }
        elseif ($file -is [System.IO.DirectoryInfo] -and $file.Parent) {
            $file.Parent.Name
        }
        else {
            $null
        }

        if ($parentDirName -and $parentDirName -match '^(?:Season\s*|S)?(\d{1,3})$|^Season\s*(\d{1,3})\b') {
            $folderSeason = if ($Matches[1]) { [int]$Matches[1] } else { [int]$Matches[2] }

            if ($folderSeason -eq $targetSeason -and $file.Name -match '(?:^|[\s\.\-_])[eE]?(\d{1,3})(?:[\s\.\-_]|$)') {
                $fileEpisode = [int]$Matches[1]
                if ($fileEpisode -eq $targetEpisode) {
                    Write-Debug "File Found (parent folder season fallback): $($file.Name)"
                    $file
                }
            }
        }
    }
}
