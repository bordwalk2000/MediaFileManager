<#
.SYNOPSIS
Sanitizes a media title or episode name into a cross-platform safe filename.

.DESCRIPTION
Normalizes titles by optionally moving leading articles ('The', 'A', 'An') to the end, replacing colons and 
parentheses cleanly, removing OS-invalid filename characters, and collapsing extra whitespace.

.PARAMETER Name
The raw title string to sanitize.

.PARAMETER MoveLeadingArticle
Moves leading 'The', 'A', or 'An' to the end of the title (e.g. 'The Matrix' -> 'Matrix, The').

.PARAMETER UseUnicodeColon
Replaces colons using the Unicode modifier letter colon (U+A789) instead of converting ': ' to ' - ' or stripping colons.

.EXAMPLE
Format-SafeFileName -Name 'The Matrix: Reloaded' -MoveLeadingArticle

Returns 'Matrix - Reloaded, The'.

.EXAMPLE
Format-SafeFileName -Name 'The Matrix: Reloaded' -UseUnicodeColon

Returns 'The Matrix' + [char]0xA789 + ' Reloaded' (replacing the colon with Unicode U+A789).

.EXAMPLE
Format-SafeFileName -Name '12:00: A Beginning' -UseUnicodeColon

Returns '12' + [char]0xA789 + '00' + [char]0xA789 + ' A Beginning'.

.NOTES
Shared filename sanitizer used by Format-TVShow and Get-MovieFolderName.
#>
Function Format-SafeFileName {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [AllowEmptyString()]
        [string]
        $Name,

        [Parameter()]
        [switch]
        $MoveLeadingArticle,

        [Parameter()]
        [switch]
        $UseUnicodeColon
    )

    begin {
        # Combine host OS invalid characters with Windows-reserved characters for SMB/cross-OS safety
        $invalidChars = ([IO.Path]::GetInvalidFileNameChars() + [char[]]('<>:"/\|?*')) | Select-Object -Unique
        # Escape regex metacharacters (such as '-' or ']') before embedding in a character class
        $invalidCharsPattern = [regex]::Escape(($invalidChars -join ''))
        Write-Debug 'Initialized invalid filename character regex pattern.'
    }

    process {
        # Return empty string immediately for blank/whitespace titles
        if ([string]::IsNullOrWhiteSpace($Name)) {
            Write-Debug 'Input name is null or whitespace; returning empty string.'
            return ''
        }

        Write-Debug "Sanitizing name '$Name' (MoveLeadingArticle=$MoveLeadingArticle, UseUnicodeColon=$UseUnicodeColon)"
        $formatted = $Name

        # Move leading articles ('The', 'A', 'An') to the end for alphabetical folder sorting
        if ($MoveLeadingArticle) {
            $formatted = $formatted -replace '^(the|a|an)\s+(.*)$', '$2, $1'
        }

        if ($UseUnicodeColon) {
            # Replace colons with Unicode modifier colon U+A789 instead of converting ': ' to ' - '
            $formatted = $formatted -replace ':', ([char]0xA789)
        }
        else {
            # Replace ': ' with ' - ' for readability across platforms
            $formatted = $formatted -replace ':\s+', ' - '
        }

        # Replace ' (' with ' - ' and remove remaining special punctuation/brackets
        $formatted = $formatted -replace '\s+\(', ' - '
        $formatted = $formatted -replace '[?(){}]', ''

        # Strip any remaining OS-invalid filename characters and collapse extra whitespace
        $formatted = $formatted -replace "[$invalidCharsPattern]", ''
        $formatted = ($formatted -replace '\s+', ' ').Trim()

        Write-Verbose "Sanitized '$Name' to '$formatted'."
        return $formatted
    }
}
