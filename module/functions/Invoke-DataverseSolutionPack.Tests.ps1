# <copyright file="Invoke-DataverseSolutionPack.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeDiscovery {
    # The integration tests need the real Power Platform CLI. The extension's own CI doesn't install it.
    $hasPac = [bool](Get-Command pac -ErrorAction Ignore)
}

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    . (Join-Path $PSScriptRoot '_resolveSolutionXmlPath.ps1')
    . (Join-Path $PSScriptRoot '_getSolutionPackFolder.ps1')
    . (Join-Path $PSScriptRoot '_invokePac.ps1')

    # Creates an unpacked solution, with the 'Managed' value that records how it was unpacked
    function New-UnpackedSolution {
        param ([string] $Path, [string] $Managed = '2', [switch] $ProjectLayout)
        $otherFolder = $ProjectLayout ? (Join-Path $Path 'src/Other') : (Join-Path $Path 'Other')
        New-Item -ItemType Directory -Path $otherFolder -Force | Out-Null
        Set-Content -Path (Join-Path $otherFolder 'Solution.xml') -Value @"
<?xml version="1.0" encoding="utf-8"?>
<ImportExportXml version="9.1.0.643">
  <SolutionManifest>
    <UniqueName>MySolution</UniqueName>
    <Version>1.2.3.4</Version>
    <Managed>$Managed</Managed>
  </SolutionManifest>
</ImportExportXml>
"@
    }
}

Describe 'Invoke-DataverseSolutionPack' {

    Context 'With pac mocked' {
        BeforeEach {
            $root = Join-Path $TestDrive ([guid]::NewGuid())
            $outputPath = Join-Path $root 'out/MySolution_1.2.3.4_Unmanaged.zip'

            # Stand-in for 'pac solution pack', which creates the zip file
            Mock _invokePac {
                $zipFile = $Arguments[[array]::IndexOf($Arguments, '--zipfile') + 1]
                Set-Content -Path $zipFile -Value 'zip'
            }
        }

        It 'should pack the folder that holds Other/Solution.xml, from pac solution unpack' {
            New-UnpackedSolution -Path "$root/unpacked"

            $result = Invoke-DataverseSolutionPack -SourcePath "$root/unpacked" -OutputPath $outputPath

            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                ($Arguments -join ' ') -eq "solution pack --zipfile $outputPath --folder $root/unpacked --packagetype Unmanaged"
            }
            $result | Should -BeOfType [System.IO.FileInfo]
            $result.FullName | Should -Be $outputPath
        }

        It 'should pack the src folder of a project from pac solution init' {
            New-UnpackedSolution -Path "$root/project" -ProjectLayout

            Invoke-DataverseSolutionPack -SourcePath "$root/project" -OutputPath $outputPath

            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[[array]::IndexOf($Arguments, '--folder') + 1] -eq "$root/project/src"
            }
        }

        It 'should accept the path of an Other/Solution.xml file' {
            New-UnpackedSolution -Path "$root/unpacked"

            Invoke-DataverseSolutionPack -SourcePath "$root/unpacked/Other/Solution.xml" -OutputPath $outputPath

            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[[array]::IndexOf($Arguments, '--folder') + 1] -eq "$root/unpacked"
            }
        }

        It 'should pass the package type to pac' {
            New-UnpackedSolution -Path "$root/unpacked" -Managed '2'

            Invoke-DataverseSolutionPack -SourcePath "$root/unpacked" -OutputPath $outputPath -PackageType Managed

            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[[array]::IndexOf($Arguments, '--packagetype') + 1] -eq 'Managed'
            }
        }

        It 'should create the output folder' {
            New-UnpackedSolution -Path "$root/unpacked"

            Invoke-DataverseSolutionPack -SourcePath "$root/unpacked" -OutputPath $outputPath

            $outputPath | Should -Exist
        }

        It 'should remove an existing zip file before it packs' {
            New-UnpackedSolution -Path "$root/unpacked"
            New-Item -ItemType Directory -Path (Split-Path $outputPath) -Force | Out-Null
            Set-Content -Path $outputPath -Value 'from an earlier build'
            Mock _invokePac {
                $zipFile = $Arguments[[array]::IndexOf($Arguments, '--zipfile') + 1]
                if (Test-Path $zipFile) { throw 'The old zip file is still there.' }
                Set-Content -Path $zipFile -Value 'zip'
            }

            { Invoke-DataverseSolutionPack -SourcePath "$root/unpacked" -OutputPath $outputPath } | Should -Not -Throw
        }

        It 'should throw when pac does not create the zip file' {
            New-UnpackedSolution -Path "$root/unpacked"
            Mock _invokePac {}

            { Invoke-DataverseSolutionPack -SourcePath "$root/unpacked" -OutputPath $outputPath } | Should -Throw "*reported success, but didn't create*"
        }
    }

    Context 'Checking the source against the package type' {
        BeforeEach {
            $root = Join-Path $TestDrive ([guid]::NewGuid())
            Mock _invokePac {}
        }

        It "should refuse to pack <packageType> from source unpacked as <source> only, before it runs pac" -ForEach @(
            @{ Managed = '0'; Source = 'Unmanaged'; PackageType = 'Managed' }
            @{ Managed = '1'; Source = 'Managed'; PackageType = 'Unmanaged' }
        ) {
            New-UnpackedSolution -Path "$root/unpacked" -Managed $Managed

            { Invoke-DataverseSolutionPack -SourcePath "$root/unpacked" -OutputPath "$root/out.zip" -PackageType $PackageType } |
                Should -Throw "*as $PackageType, because its source was unpacked as $Source only*'--packagetype Both'*"
            Should -Invoke _invokePac -Exactly -Times 0
        }

        It 'should throw when Solution.xml has a Managed element that is not 0, 1 or 2' {
            New-UnpackedSolution -Path "$root/unpacked" -Managed 'yes'

            { Invoke-DataverseSolutionPack -SourcePath "$root/unpacked" -OutputPath "$root/out.zip" } |
                Should -Throw "*has no 'SolutionManifest/Managed' element with the value 0, 1 or 2*"
        }

        It 'should throw when Solution.xml has no Managed element' {
            New-Item -ItemType Directory -Path "$root/unpacked/Other" -Force | Out-Null
            Set-Content -Path "$root/unpacked/Other/Solution.xml" -Value '<ImportExportXml><SolutionManifest><Version>1.0</Version></SolutionManifest></ImportExportXml>'

            { Invoke-DataverseSolutionPack -SourcePath "$root/unpacked" -OutputPath "$root/out.zip" } |
                Should -Throw "*has no 'SolutionManifest/Managed' element with the value 0, 1 or 2*"
        }

        It 'should throw for the path of a Solution.xml file that is not in an Other folder' {
            New-Item -ItemType Directory -Path "$root/loose" -Force | Out-Null
            Set-Content -Path "$root/loose/Solution.xml" -Value '<ImportExportXml><SolutionManifest><Managed>2</Managed></SolutionManifest></ImportExportXml>'

            { Invoke-DataverseSolutionPack -SourcePath "$root/loose/Solution.xml" -OutputPath "$root/out.zip" } |
                Should -Throw "*must be in a folder named 'Other'*"
            Should -Invoke _invokePac -Exactly -Times 0
        }
    }

    Context 'With the real pac' -Tag 'Integration' -Skip:(!$hasPac) {
        BeforeAll {
            # A real solution project, from 'pac solution init'
            $project = Join-Path $TestDrive 'RealProject'
            & pac solution init --publisher-name zfsample --publisher-prefix zfs --outputDirectory $project | Out-Null
        }

        It 'should create a zip whose Solution.xml records the package type <packageType>' -ForEach @(
            @{ PackageType = 'Unmanaged'; ManagedValue = '0' }
            @{ PackageType = 'Managed'; ManagedValue = '1' }
        ) {
            Mock Write-Host {}
            $zipPath = Join-Path $TestDrive "real_$PackageType.zip"

            Invoke-DataverseSolutionPack -SourcePath $project -OutputPath $zipPath -PackageType $PackageType

            Add-Type -AssemblyName System.IO.Compression.FileSystem
            $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
            try {
                $reader = [IO.StreamReader]::new($zip.GetEntry('solution.xml').Open())
                $solutionXml = [xml]$reader.ReadToEnd()
                $reader.Dispose()
            }
            finally {
                $zip.Dispose()
            }
            $solutionXml.ImportExportXml.SolutionManifest.Managed | Should -Be $ManagedValue
        }
    }
}
