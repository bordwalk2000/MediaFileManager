<#
.SYNOPSIS
Creates a new movie folder structure with predefined subfolders.

.DESCRIPTION
This function creates an optional parent movie folder and a set of predefined subfolders for special
features such as 'Behind The Scenes', 'Deleted Scenes', 'Featurettes', and others at the specified location.

.PARAMETER MovieFolderName
The optional name of the movie folder to be created inside SaveLocation.

.PARAMETER SaveLocation
The path where the movie folder and/or its subfolders will be created. This parameter is mandatory.

.EXAMPLE
New-MovieSubFolders -MovieFolderName "NewMovie" -SaveLocation "C:\Movies"

Creates a new folder named "NewMovie" in the "C:\Movies" directory with the predefined subfolders.

.EXAMPLE
New-MovieSubFolders .

Creates the predefined subfolders in the current directory.

.NOTES
Author: Bradley Herbst
Created: Oct 13, 2021
#>
Function New-MovieSubFolders {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute(
        'PSUseSingularNouns',
        '',
        Justification = 'Preserves existing exported cmdlet name for backward compatibility.'
    )]
    [CmdletBinding(SupportsShouldProcess)]
    param (
        [Parameter()]
        [string]
        $MovieFolderName,

        [Parameter(
            Mandatory,
            Position = 0,
            ValueFromPipeline,
            ValueFromPipelineByPropertyName,
            HelpMessage = 'Path to create the empty movie folders.'
        )]
        [Alias('PSPath')]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]
        $SaveLocation
    )

    begin {
        # Standard Plex/Jellyfin extras subfolder names
        $folders = @(
            'Behind The Scenes',
            'Deleted Scenes',
            'Featurettes',
            'Interviews',
            'Scenes',
            'Shorts',
            'Trailers',
            'Other'
        )
    }

    process {
        # Resolve target parent directory against PowerShell's current location ($PWD)
        $resolvedSaveLocation = (Resolve-Path -LiteralPath $SaveLocation).ProviderPath
        $targetRoot = if (-not [string]::IsNullOrWhiteSpace($MovieFolderName)) {
            Join-Path -Path $resolvedSaveLocation -ChildPath $MovieFolderName
        }
        else {
            $resolvedSaveLocation
        }

        Write-Verbose "Ensuring special features subfolders exist in '$targetRoot'."
        Write-Debug "SaveLocation='$resolvedSaveLocation'; MovieFolderName='$MovieFolderName'; TargetRoot='$targetRoot'"

        # Create the movie root folder if -MovieFolderName was given and doesn't already exist
        if (-not (Test-Path -LiteralPath $targetRoot)) {
            if ($PSCmdlet.ShouldProcess($targetRoot, 'Create movie directory')) {
                Write-Verbose "Creating movie directory '$targetRoot'."
                $null = New-Item -ItemType Directory -Path ([WildcardPattern]::Escape($resolvedSaveLocation)) -Name $MovieFolderName -ErrorAction Stop
            }
        }

        # Create each missing special features subfolder under the target movie directory
        foreach ($folder in $folders) {
            $subFolderPath = Join-Path -Path $targetRoot -ChildPath $folder
            if (-not (Test-Path -LiteralPath $subFolderPath)) {
                if ($PSCmdlet.ShouldProcess($subFolderPath, 'Create special features subfolder')) {
                    Write-Verbose "Creating subfolder '$subFolderPath'."
                    $null = New-Item -ItemType Directory -Path ([WildcardPattern]::Escape($targetRoot)) -Name $folder -ErrorAction Stop
                }
            }
            else {
                Write-Debug "Subfolder '$subFolderPath' already exists; skipping."
            }
        }
    }
}
