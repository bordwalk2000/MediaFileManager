<#
.SYNOPSIS
Recreates a folder and file structure to allow testing against a copy of media source
files so that if something doesn't go as expected, the actual files are unchanged.

.DESCRIPTION
Will recreate a folder structure including all subfolders and files by creating 0KB placeholder files.

The test folder will be saved in the root of the user profile directory unless a different
destination folder location is specified.

.PARAMETER SourceFolder
Specify the path to the folder that you want to create a test copy of.

.PARAMETER DestinationFolder
Specify the location where you want the test folder structure to be saved. By default it goes
to the root of the user profile directory.

.EXAMPLE
PS> Copy-FolderStructure './Warehouse 13/'

Will create a copy of every file and folder under './Warehouse 13/' with 0KB placeholder files
under the user home directory.

.NOTES
Author: Bradley Herbst
Created: October 9th, 2017
#>
Function Copy-FolderStructure {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        # Source media folder whose directory tree and filenames will be mirrored
        [Parameter(
            Mandatory,
            Position = 0
        )]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]
        $SourceFolder,

        # Destination root directory where the copy folder will be created (defaults to user profile)
        [Parameter()]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]
        $DestinationFolder = [Environment]::GetFolderPath('UserProfile')
    )

    # Resolve paths relative to PowerShell's current location ($PWD)
    $resolvedSource = (Resolve-Path -LiteralPath $SourceFolder).ProviderPath
    $resolvedDest = (Resolve-Path -LiteralPath $DestinationFolder).ProviderPath
    $rootFolderName = Split-Path -Path $resolvedSource -Leaf
    $targetRoot = Join-Path -Path $resolvedDest -ChildPath $rootFolderName

    Write-Verbose "Mirroring folder structure from '$resolvedSource' to '$targetRoot'."
    Write-Debug "Resolved source='$resolvedSource'; destination='$resolvedDest'; rootFolder='$rootFolderName'"

    # Create the top-level mirrored folder in the destination directory
    if ($PSCmdlet.ShouldProcess($targetRoot, 'Create test folder structure root')) {
        # Escape wildcards in -Path because New-Item lacks -LiteralPath and folders may contain '[' or ']'
        $null = New-Item -ItemType Directory -Path ([WildcardPattern]::Escape($resolvedDest)) -Name $rootFolderName -ErrorAction Stop
        Write-Output "Copy folder created at $targetRoot"
    }

    # Walk the source tree and recreate every subfolder and 0KB placeholder file
    Get-ChildItem -LiteralPath $resolvedSource -Recurse | ForEach-Object {
        $relativePath = [IO.Path]::GetRelativePath($resolvedSource, $_.FullName)
        $targetPath = Join-Path -Path $targetRoot -ChildPath $relativePath
        $targetParent = Split-Path -Path $targetPath -Parent
        Write-Debug "Mirroring '$($_.FullName)' -> '$targetPath'"

        if ($_.PSIsContainer) {
            # Create corresponding subdirectory
            if ($PSCmdlet.ShouldProcess($targetPath, 'Create directory')) {
                Write-Verbose "Creating directory '$targetPath'."
                $null = New-Item -ItemType Directory -Path ([WildcardPattern]::Escape($targetParent)) -Name $_.Name -ErrorAction Stop
            }
        }
        else {
            # Create empty 0KB placeholder file so media operations can be tested safely
            if ($PSCmdlet.ShouldProcess($targetPath, 'Create 0KB placeholder file')) {
                Write-Verbose "Creating 0KB placeholder file '$targetPath'."
                $null = New-Item -ItemType File -Path ([WildcardPattern]::Escape($targetParent)) -Name $_.Name -ErrorAction Stop
            }
        }
    }

    Write-Verbose "Finished mirroring folder structure at '$targetRoot'."
}
