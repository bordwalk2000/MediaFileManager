<#
.SYNOPSIS
Pester tests for the MediaFileManager module manifest, build scripts, test coverage, syntax, and documentation.

.DESCRIPTION
Validates the module manifest metadata, verifies every Private and Public module file has a
corresponding Pester test file, parses every module and test script for syntax errors, enforces
comment-based help and inline comments across all source and test scripts, checks build script
references, and runs PSScriptAnalyzer when available.

.EXAMPLE
Invoke-Pester -Path .\Tests\MediaFileManager.Module.Tests.ps1

Runs all module-level structural, coverage, syntax, and documentation checks.

.NOTES
Author: Bradley Herbst
Executed automatically before module builds via Start-ModuleBuild.ps1.
#>
BeforeDiscovery {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    $privateScripts = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'Source' 'Private') -Filter '*.ps1' -File)
    $publicScripts = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'Source' 'Public') -Filter '*.ps1' -File)
    $rootScripts = @(
        Get-Item -LiteralPath (Join-Path $repoRoot 'Start-ModuleBuild.ps1')
        Get-Item -LiteralPath (Join-Path $repoRoot 'Install-Requirements.ps1')
    )
    $testScripts = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'Tests') -Filter '*.ps1' -File -Recurse)

    # Discovery-time test cases for syntax, help, and inline comment checks across all source and test scripts
    $script:DiscoveryScripts = @(
        foreach ($s in ($privateScripts + $publicScripts + $rootScripts + $testScripts)) {
            @{ Name = $s.Name; FullName = $s.FullName }
        }
    )

    # Discovery-time test cases ensuring every Private/Public module file has a matching Pester test
    $script:DiscoveryModuleFiles = @(
        foreach ($s in ($privateScripts + $publicScripts)) {
            $scopeFolder = Split-Path -Path $s.DirectoryName -Leaf
            @{
                RelativeName = "$scopeFolder/$($s.Name)"
                ExpectedTest = Join-Path $repoRoot 'Tests' $scopeFolder "$($s.BaseName).Tests.ps1"
            }
        }
    )
}

BeforeAll {
    $script:RepoRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:ManifestPath = Join-Path $script:RepoRoot 'Source' 'MediaFileManager.psd1'

    # Collect all source scripts for PSScriptAnalyzer validation at runtime
    $privateScripts = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'Source' 'Private') -Filter '*.ps1' -File)
    $publicScripts = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'Source' 'Public') -Filter '*.ps1' -File)
    $rootScripts = @(
        Get-Item -LiteralPath (Join-Path $script:RepoRoot 'Start-ModuleBuild.ps1')
        Get-Item -LiteralPath (Join-Path $script:RepoRoot 'Install-Requirements.ps1')
    )

    $script:AllScripts = $privateScripts + $publicScripts + $rootScripts
}

Describe 'MediaFileManager Module & Scripts' {
    It 'has a valid module manifest data file with expected metadata' {
        $manifest = Import-PowerShellDataFile -Path $script:ManifestPath

        # Verify manifest properties align with ModuleBuilder and gallery best practices
        $manifest.RootModule | Should -BeExactly 'MediaFileManager.psm1'
        $manifest.PowerShellVersion | Should -BeExactly '7.0'
        $manifest.ContainsKey('VariablesToExport') | Should -BeTrue
        $manifest.VariablesToExport | Should -BeNullOrEmpty
        $manifest.PrivateData.PSData.LicenseUri | Should -Match 'LICENSE\.md$'
    }

    It 'has a matching Pester test file for <RelativeName>' -ForEach $script:DiscoveryModuleFiles {
        # Every file in Source/Private or Source/Public must have a matching *.Tests.ps1 file
        Test-Path -LiteralPath $ExpectedTest -PathType Leaf | Should -BeTrue
    }

    It 'parses cleanly with zero PowerShell syntax errors: <Name>' -ForEach $script:DiscoveryScripts {
        $tokens = $null
        $parseErrors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile($FullName, [ref]$tokens, [ref]$parseErrors)

        $parseErrors | Should -HaveCount 0
    }

    It 'contains comment-based help and inline comments: <Name>' -ForEach $script:DiscoveryScripts {
        $content = Get-Content -LiteralPath $FullName -Raw
        $lines = Get-Content -LiteralPath $FullName

        # Verify required comment-based help sections are present
        $content | Should -Match '\.SYNOPSIS'
        $content | Should -Match '\.DESCRIPTION'
        $content | Should -Match '\.EXAMPLE'
        $content | Should -Match '\.NOTES'

        # Verify at least one inline '#' comment outside help blocks and #Requires directives
        $inlineComments = $lines | Where-Object {
            $trimmed = $_.TrimStart()
            $trimmed.StartsWith('#') -and -not $trimmed.StartsWith('#>') -and -not $trimmed.StartsWith('#Requires')
        }
        $inlineComments | Should -Not -BeNullOrEmpty
    }

    It 'Start-ModuleBuild.ps1 references existing manifest, test runner, and README paths' {
        $buildScript = Get-Content -LiteralPath (Join-Path $script:RepoRoot 'Start-ModuleBuild.ps1') -Raw

        # Confirm cross-platform Join-Path usage and pre-build test gating
        $buildScript | Should -Match 'Join-Path'
        $buildScript | Should -Match 'Invoke-Tests\.ps1'
        Test-Path -LiteralPath $script:ManifestPath | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:RepoRoot 'Tests' 'Invoke-Tests.ps1') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:RepoRoot 'README.md') | Should -BeTrue
    }

    It 'passes PSScriptAnalyzer checks when PSScriptAnalyzer is available' -Skip:(-not (Get-Module -ListAvailable -Name PSScriptAnalyzer)) {
        # Run PSScriptAnalyzer Error/Warning checks against all module and root scripts
        $findings = foreach ($script in $script:AllScripts) {
            Invoke-ScriptAnalyzer -Path $script.FullName -Severity Error, Warning
        }

        $findings | Should -BeNullOrEmpty
    }
}
