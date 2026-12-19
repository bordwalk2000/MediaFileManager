<#
.SYNOPSIS
Pester unit tests for the Format-SafeFileName public function.

.DESCRIPTION
Verifies title sanitization rules including moving leading articles ('The', 'A', 'An'),
colon normalization (dash vs. Unicode U+A789), parenthesis formatting, invalid character stripping,
whitespace collapsing, and pipeline processing.

.EXAMPLE
Invoke-Pester -Path .\Tests\Public\Format-SafeFileName.Tests.ps1

Runs all unit tests for Format-SafeFileName.

.NOTES
Author: Bradley Herbst
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Tests' 'Load-ModuleSource.ps1')
}

Describe 'Format-SafeFileName' {
    It 'sanitizes "<InputName>" into "<Expected>"' -ForEach @(
        # Leading article relocation cases
        @{ InputName = 'The Matrix'; MoveArticle = $true; UnicodeColon = $false; Expected = 'Matrix, The' }
        @{ InputName = 'A Quiet Place'; MoveArticle = $true; UnicodeColon = $false; Expected = 'Quiet Place, A' }
        @{ InputName = 'An American Werewolf'; MoveArticle = $true; UnicodeColon = $false; Expected = 'American Werewolf, An' }
        @{ InputName = 'The Matrix'; MoveArticle = $false; UnicodeColon = $false; Expected = 'The Matrix' }
        # Colon handling with and without -UseUnicodeColon
        @{ InputName = 'The Matrix: Reloaded'; MoveArticle = $false; UnicodeColon = $true; Expected = "The Matrix$([char]0xA789) Reloaded" }
        @{ InputName = 'The Matrix: Reloaded'; MoveArticle = $false; UnicodeColon = $false; Expected = 'The Matrix - Reloaded' }
        @{ InputName = 'Star Trek: Deep Space Nine'; MoveArticle = $true; UnicodeColon = $false; Expected = 'Star Trek - Deep Space Nine' }
        @{ InputName = '12:00: High Noon'; MoveArticle = $false; UnicodeColon = $true; Expected = "12$([char]0xA789)00$([char]0xA789) High Noon" }
        @{ InputName = '12:00: High Noon'; MoveArticle = $false; UnicodeColon = $false; Expected = '1200 - High Noon' }
        # Parentheses, invalid OS characters, whitespace, and blank strings
        @{ InputName = 'Pilot (Part 1)'; MoveArticle = $false; UnicodeColon = $false; Expected = 'Pilot - Part 1' }
        @{ InputName = 'Who? What?! {Test}'; MoveArticle = $false; UnicodeColon = $false; Expected = 'Who What! Test' }
        @{ InputName = 'Bad<>:"/\|?*Chars'; MoveArticle = $false; UnicodeColon = $false; Expected = 'BadChars' }
        @{ InputName = '  Extra   Spaces   Here  '; MoveArticle = $false; UnicodeColon = $false; Expected = 'Extra Spaces Here' }
        @{ InputName = '   '; MoveArticle = $true; UnicodeColon = $true; Expected = '' }
        @{ InputName = ''; MoveArticle = $false; UnicodeColon = $false; Expected = '' }
    ) {
        # Build splat table based on test case flags
        $params = @{ Name = $InputName }
        if ($MoveArticle) { $params.MoveLeadingArticle = $true }
        if ($UnicodeColon) { $params.UseUnicodeColon = $true }

        Format-SafeFileName @params | Should -BeExactly $Expected
    }

    It 'supports pipeline input for multiple titles' {
        # Verify process block transforms every pipelined title
        $results = @('The Godfather', 'The Dark Knight: Rises') | Format-SafeFileName -MoveLeadingArticle

        $results | Should -HaveCount 2
        $results[0] | Should -BeExactly 'Godfather, The'
        $results[1] | Should -BeExactly 'Dark Knight - Rises, The'
    }
}
