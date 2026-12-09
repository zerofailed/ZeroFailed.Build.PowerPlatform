# <copyright file="Invoke-DataverseSolutionChecker.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    . (Join-Path $PSScriptRoot '_invokePac.ps1')

    Add-Type -AssemblyName System.IO.Compression.FileSystem

    # Stand-in for 'pac solution check', which writes the results zip that the service returns, holding a SARIF file
    function Write-CheckerResultsZip {
        param ([string] $Folder, [string] $Name = 'MySolution_results.zip', [string] $SarifName = 'MySolution.sarif')
        $path = Join-Path $Folder $Name
        $zip = [IO.Compression.ZipFile]::Open($path, [IO.Compression.ZipArchiveMode]::Create)
        try {
            $writer = [IO.StreamWriter]::new($zip.CreateEntry($SarifName).Open())
            $writer.Write('{ "version": "2.1.0", "runs": [] }')
            $writer.Dispose()
        }
        finally {
            $zip.Dispose()
        }
    }

    function Get-PacArgument {
        param ([string[]] $Arguments, [string] $Name)
        $index = [array]::IndexOf($Arguments, $Name)
        $index -ge 0 ? $Arguments[$index + 1] : $null
    }
}

Describe 'Invoke-DataverseSolutionChecker' {

    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        New-Item -ItemType Directory -Path $root | Out-Null
        $zipPath = Join-Path $root 'MySolution_1.2.3.4_Unmanaged.zip'
        Set-Content -Path $zipPath -Value 'zip'
        $outputPath = Join-Path $root 'checker'

        Mock _invokePac { Write-CheckerResultsZip -Folder (Get-PacArgument $Arguments '--outputDirectory') }
    }

    Context 'Running pac' {
        It 'should check the zip file, with full paths, and only the arguments it was given' {
            Push-Location $root
            try {
                Invoke-DataverseSolutionChecker -SolutionZipPath ./MySolution_1.2.3.4_Unmanaged.zip -OutputPath ./checker | Out-Null
            }
            finally {
                Pop-Location
            }

            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                ($Arguments -join ' ') -eq "solution check --path $zipPath --outputDirectory $outputPath"
            }
        }

        It 'should pass the environment, rule set, geography, rule overrides and excluded files' {
            $overridesPath = Join-Path $root 'ruleOverrides.json'
            Set-Content -Path $overridesPath -Value '[]'

            Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath -EnvironmentUrl 'https://contoso-dev.crm.dynamics.com' -RuleSet 'AppSource Certification' -Geo Europe -RuleOverridesPath $overridesPath -ExcludedFiles ' a.js ', '', 'b/*.js' | Out-Null

            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                (Get-PacArgument $Arguments '--environment') -eq 'https://contoso-dev.crm.dynamics.com' -and
                (Get-PacArgument $Arguments '--ruleSet') -eq 'AppSource Certification' -and
                (Get-PacArgument $Arguments '--geo') -eq 'Europe' -and
                (Get-PacArgument $Arguments '--ruleLevelOverride') -eq $overridesPath -and
                (Get-PacArgument $Arguments '--excludedFiles') -eq 'a.js,b/*.js'
            }
        }

        It 'should create the output folder' {
            Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath | Out-Null

            $outputPath | Should -Exist
        }
    }

    Context 'Returning the SARIF files' {
        It 'should extract each results zip into a folder of the same name, and return the SARIF files' {
            Mock _invokePac {
                $folder = Get-PacArgument $Arguments '--outputDirectory'
                Write-CheckerResultsZip -Folder $folder -Name 'first.zip' -SarifName 'first.sarif'
                Write-CheckerResultsZip -Folder $folder -Name 'second.ZIP' -SarifName 'second.SARIF'
            }

            $result = Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath

            $result | Should -HaveCount 2
            $result[0] | Should -BeOfType [System.IO.FileInfo]
            @($result.FullName | Sort-Object) | Should -Be @((Join-Path $outputPath 'first/first.sarif'), (Join-Path $outputPath 'second/second.SARIF'))
        }

        It 'should return a SARIF file that pac writes outside a zip' {
            Mock _invokePac { Set-Content -Path (Join-Path (Get-PacArgument $Arguments '--outputDirectory') 'results.sarif') -Value '{}' }

            $result = Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath

            $result.FullName | Should -Be (Join-Path $outputPath 'results.sarif')
        }

        It 'should throw when pac writes no SARIF file' {
            Mock _invokePac { Set-Content -Path (Join-Path (Get-PacArgument $Arguments '--outputDirectory') 'summary.md') -Value '' }

            { Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath } | Should -Throw "*reported success, but didn't write a SARIF file*"
        }
    }

    Context 'Checking the arguments before it runs pac' {
        It 'should throw when the solution zip file does not exist' {
            { Invoke-DataverseSolutionChecker -SolutionZipPath (Join-Path $root 'missing.zip') -OutputPath $outputPath } | Should -Throw "*missing.zip' doesn't exist*"
            Should -Invoke _invokePac -Exactly -Times 0
        }

        It "should throw when the zip file's path contains '<character>', which pac reads as a pattern" -ForEach @(
            @{ Character = '[' }
            @{ Character = '{' }
        ) {
            $folder = New-Item -ItemType Directory -Path (Join-Path $root "a$($Character)b")
            $patternZipPath = Join-Path $folder.FullName 'MySolution.zip'
            Set-Content -LiteralPath $patternZipPath -Value 'zip'

            { Invoke-DataverseSolutionChecker -SolutionZipPath $patternZipPath -OutputPath $outputPath } | Should -Throw '*contains one of the characters * ? `[ `] { }*'
            Should -Invoke _invokePac -Exactly -Times 0
            $outputPath | Should -Not -Exist
        }

        It 'should throw when the rule overrides file does not exist' {
            { Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath -RuleOverridesPath (Join-Path $root 'missing.json') } | Should -Throw "*rule overrides file*missing.json' doesn't exist*"
            Should -Invoke _invokePac -Exactly -Times 0
        }

        It 'should throw when an excluded file contains a comma' {
            { Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath -ExcludedFiles 'a.js,b.js' } | Should -Throw "*'a.js,b.js' contains a comma*"
            Should -Invoke _invokePac -Exactly -Times 0
        }

        It 'should throw when the output path is a file' {
            Set-Content -Path $outputPath -Value ''

            { Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath } | Should -Throw '*is a file. It must be a folder*'
            Should -Invoke _invokePac -Exactly -Times 0
        }

        It 'should throw, and leave the folder as it was, when the output folder is not empty' {
            New-Item -ItemType Directory -Path $outputPath | Out-Null
            Set-Content -Path (Join-Path $outputPath '.earlier') -Value 'from an earlier run'

            { Invoke-DataverseSolutionChecker -SolutionZipPath $zipPath -OutputPath $outputPath } | Should -Throw "*isn't empty*"
            Should -Invoke _invokePac -Exactly -Times 0
            Join-Path $outputPath '.earlier' | Should -Exist
        }
    }
}
