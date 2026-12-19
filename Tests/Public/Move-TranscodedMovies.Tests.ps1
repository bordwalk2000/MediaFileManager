<#
.SYNOPSIS
Pester unit tests for the Move-TranscodedMovies public function.

.DESCRIPTION
Verifies moving idle transcoded movie folders into matching letter-range directories (0-9, A-M, N-Z),
cleaning empty subdirectories, skipping recently modified or empty folders, warning on unmatched
leading characters, throwing on missing destinations, honoring -WhatIf, and Windows drive discovery.

.EXAMPLE
Invoke-Pester -Path .\Tests\Public\Move-TranscodedMovies.Tests.ps1

Runs all tests for Move-TranscodedMovies.

.NOTES
Author: Bradley Herbst
Uses Pester $TestDrive for isolated transcoded and destination library folders.
#>
BeforeAll {
    # Dot-source all Private and Public module functions into the test scope
    . (Join-Path (Split-Path $PSScriptRoot -Parent) 'Load-ModuleSource.ps1')
}

Describe 'Move-TranscodedMovies' {
    BeforeEach {
        # Build isolated transcoded source and letter-ranged destination directories
        $script:RunRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $script:Transcoded = Join-Path $script:RunRoot 'Transcoded'
        $script:Library = Join-Path $script:RunRoot 'Movies'
        $script:Range09 = Join-Path $script:Library '0-9'
        $script:RangeAM = Join-Path $script:Library 'A-M'
        $script:RangeNZ = Join-Path $script:Library 'N-Z'

        foreach ($dir in @($script:Transcoded, $script:Range09, $script:RangeAM, $script:RangeNZ)) {
            $null = New-Item -ItemType Directory -Path $dir -Force
        }
    }

    It 'moves idle movie folders (including nested files) and cleans empty subdirs' {
        # Movie 1: top-level file, old LastWriteTime -> A-M
        $movieA = Join-Path $script:Transcoded 'Avatar (2009)'
        $null = New-Item -ItemType Directory -Path $movieA -Force
        $null = New-Item -ItemType Directory -Path (Join-Path $movieA 'EmptyExtras') -Force
        $fileA = New-Item -ItemType File -Path (Join-Path $movieA 'Avatar.mkv') -Force
        $fileA.LastWriteTime = (Get-Date).AddHours(-30)

        # Movie 2: file nested in a subfolder, old LastWriteTime -> 0-9
        $movie9 = Join-Path $script:Transcoded '1917 (2019)'
        $sub9 = Join-Path $movie9 'Feature'
        $null = New-Item -ItemType Directory -Path $sub9 -Force
        $file9 = New-Item -ItemType File -Path (Join-Path $sub9 '1917.mkv') -Force
        $file9.LastWriteTime = (Get-Date).AddHours(-25)

        # Movie 3: recently modified file -> should NOT move
        $movieRecent = Join-Path $script:Transcoded 'Tron (1982)'
        $null = New-Item -ItemType Directory -Path $movieRecent -Force
        $fileRecent = New-Item -ItemType File -Path (Join-Path $movieRecent 'Tron.mkv') -Force
        $fileRecent.LastWriteTime = (Get-Date).AddHours(-1)

        # Movie 4: completely empty folder -> should NOT move
        $movieEmpty = Join-Path $script:Transcoded 'Blank Movie'
        $null = New-Item -ItemType Directory -Path $movieEmpty -Force

        Move-TranscodedMovies -TranscodedFolder $script:Transcoded -MovieDirectoryLocations $script:Library -HoursLastWrite 20

        # Verify idle movies moved, empty subdir was removed, and recent/empty folders stayed put
        Test-Path -LiteralPath (Join-Path $script:RangeAM 'Avatar (2009)') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:RangeAM 'Avatar (2009)' 'EmptyExtras') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:Range09 '1917 (2019)' 'Feature' '1917.mkv') | Should -BeTrue
        Test-Path -LiteralPath $movieRecent | Should -BeTrue
        Test-Path -LiteralPath $movieEmpty | Should -BeTrue
    }

    It 'warns when no letter-range folder matches the movie starting character' {
        $movieSpecial = Join-Path $script:Transcoded '!Special Movie'
        $null = New-Item -ItemType Directory -Path $movieSpecial -Force
        $file = New-Item -ItemType File -Path (Join-Path $movieSpecial 'movie.mkv') -Force
        $file.LastWriteTime = (Get-Date).AddHours(-24)

        $warnings = @()
        Move-TranscodedMovies -TranscodedFolder $script:Transcoded -MovieDirectoryLocations $script:Library -WarningVariable warnings -WarningAction SilentlyContinue

        $warnings | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $movieSpecial | Should -BeTrue
    }

    It 'throws a terminating error instead of exiting when MovieDirectoryLocations cannot be determined' {
        # Ensure Windows Get-Volume returns empty so auto-discovery finds nothing
        if ($IsWindows) {
            Mock Get-Volume { @() }
        }

        { Move-TranscodedMovies -TranscodedFolder $script:Transcoded } | Should -Throw '*MovieDirectoryLocations*'
    }

    It 'supports -WhatIf without moving folders' {
        $movieA = Join-Path $script:Transcoded 'Arrival (2016)'
        $null = New-Item -ItemType Directory -Path $movieA -Force
        $fileA = New-Item -ItemType File -Path (Join-Path $movieA 'Arrival.mkv') -Force
        $fileA.LastWriteTime = (Get-Date).AddHours(-30)

        Move-TranscodedMovies -TranscodedFolder $script:Transcoded -MovieDirectoryLocations $script:Library -WhatIf

        Test-Path -LiteralPath $movieA | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:RangeAM 'Arrival (2016)') | Should -BeFalse
    }

    It 'auto-discovers Windows fixed volume Movies folders' -Skip:(-not $IsWindows) {
        # Mock Windows volume discovery and verify string paths (not PSCustomObject) reach Get-ChildItem
        Mock Get-Volume {
            [PSCustomObject]@{ DriveType = 'Fixed'; DriveLetter = 'Z' }
        }
        Mock Test-Path { $true } -ParameterFilter { $LiteralPath -eq 'Z:\Movies' }
        Mock Get-ChildItem { @() } -ParameterFilter { $LiteralPath -contains 'Z:\Movies' }

        { Move-TranscodedMovies -TranscodedFolder $script:Transcoded -ErrorAction Stop } | Should -Not -Throw
        Should -Invoke Get-ChildItem -Times 1 -ParameterFilter { $LiteralPath -contains 'Z:\Movies' }
    }
}
