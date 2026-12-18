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
Replaces colons without a trailing space using the Unicode modifier letter colon (U+A789) instead of stripping them.

.EXAMPLE
Format-SafeFileName -Name 'The Matrix: Reloaded' -MoveLeadingArticle

Returns 'Matrix, The - Reloaded'.

.EXAMPLE
Format-SafeFileName -Name '12:00: A Beginning' -UseUnicodeColon

Returns '12' + [char]0xA789 + '00 - A Beginning' (replacing the standalone colon with Unicode U+A789).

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
    }

    process {
        # Return empty string immediately for blank/whitespace titles
        if ([string]::IsNullOrWhiteSpace($Name)) {
            return ''
        }

        $formatted = $Name

        # Move leading articles ('The', 'A', 'An') to the end for alphabetical folder sorting
        if ($MoveLeadingArticle) {
            $formatted = $formatted -replace '^(the|a|an)\s+(.*)$', '$2, $1'
        }

        # Replace ': ' with ' - ' for readability across platforms
        $formatted = $formatted -replace ':\s+', ' - '

        # Optionally preserve standalone colons (e.g. '24:00') using Unicode modifier colon U+A789
        if ($UseUnicodeColon) {
            $formatted = $formatted -replace ':', ([char]0xA789)
        }

        # Replace ' (' with ' - ' and remove remaining special punctuation/brackets
        $formatted = $formatted -replace '\s+\(', ' - '
        $formatted = $formatted -replace '[?(){}]', ''

        # Strip any remaining OS-invalid filename characters and collapse extra whitespace
        $formatted = $formatted -replace "[$invalidCharsPattern]", ''
        $formatted = ($formatted -replace '\s+', ' ').Trim()

        return $formatted
    }
}
