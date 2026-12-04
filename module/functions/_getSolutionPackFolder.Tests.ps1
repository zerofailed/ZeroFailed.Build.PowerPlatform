# <copyright file="_getSolutionPackFolder.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    . (Join-Path $PSScriptRoot '_resolveSolutionXmlPath.ps1')

    # Creates 'Solution.xml' in a folder, with an optional 'Managed' element
    function New-SolutionXml {
        param ([string] $Folder, [string] $Managed)
        New-Item -ItemType Directory -Path $Folder -Force | Out-Null
        $managedElement = $PSBoundParameters.ContainsKey('Managed') ? "<Managed>$Managed</Managed>" : ''
        Set-Content -Path (Join-Path $Folder 'Solution.xml') -Value "<ImportExportXml><SolutionManifest><Version>1.0</Version>$managedElement</SolutionManifest></ImportExportXml>"
    }
}

Describe '_getSolutionPackFolder' {

    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
    }

    It "should return the parent of 'Other', for a folder from pac solution unpack" {
        New-SolutionXml -Folder "$root/unpacked/Other" -Managed '2'

        _getSolutionPackFolder -SourcePath "$root/unpacked" -PackageType Unmanaged | Should -Be "$root/unpacked"
    }

    It "should return the 'src' folder, for a project from pac solution init" {
        New-SolutionXml -Folder "$root/project/src/Other" -Managed '2'

        _getSolutionPackFolder -SourcePath "$root/project" -PackageType Managed | Should -Be "$root/project/src"
    }

    It "should accept the Managed value <managed> for the package type <packageType>" -ForEach @(
        @{ Managed = '0'; PackageType = 'Unmanaged' }
        @{ Managed = '1'; PackageType = 'Managed' }
        @{ Managed = '2'; PackageType = 'Unmanaged' }
        @{ Managed = '2'; PackageType = 'Managed' }
        @{ Managed = ' 2 '; PackageType = 'Managed' }
    ) {
        New-SolutionXml -Folder "$root/unpacked/Other" -Managed $Managed

        { _getSolutionPackFolder -SourcePath "$root/unpacked" -PackageType $PackageType } | Should -Not -Throw
    }

    It "should refuse the Managed value <managed> for the package type <packageType>" -ForEach @(
        @{ Managed = '0'; PackageType = 'Managed'; Source = 'Unmanaged' }
        @{ Managed = '1'; PackageType = 'Unmanaged'; Source = 'Managed' }
    ) {
        New-SolutionXml -Folder "$root/unpacked/Other" -Managed $Managed

        { _getSolutionPackFolder -SourcePath "$root/unpacked" -PackageType $PackageType } |
            Should -Throw "*as $PackageType, because its source was unpacked as $Source only*"
    }

    It "should throw when the Managed element is '<managed>'" -ForEach @(
        @{ Managed = 'yes' }
        @{ Managed = '' }
    ) {
        New-SolutionXml -Folder "$root/unpacked/Other" -Managed $Managed

        { _getSolutionPackFolder -SourcePath "$root/unpacked" -PackageType Unmanaged } |
            Should -Throw "*has no 'SolutionManifest/Managed' element with the value 0, 1 or 2*"
    }

    It 'should throw when there is no Managed element' {
        New-SolutionXml -Folder "$root/unpacked/Other"

        { _getSolutionPackFolder -SourcePath "$root/unpacked" -PackageType Unmanaged } |
            Should -Throw "*has no 'SolutionManifest/Managed' element with the value 0, 1 or 2*"
    }

    It "should throw for a Solution.xml file that is not in a folder named 'Other'" {
        New-SolutionXml -Folder "$root/loose" -Managed '2'

        { _getSolutionPackFolder -SourcePath "$root/loose/Solution.xml" -PackageType Unmanaged } |
            Should -Throw "*must be in a folder named 'Other'*"
    }
}
