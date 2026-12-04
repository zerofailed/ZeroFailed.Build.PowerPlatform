# <copyright file="Get-DataverseSolutionVersion.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    . (Join-Path $PSScriptRoot '_resolveSolutionXmlPath.ps1')

    function New-SolutionXml {
        param ([string] $Path, [string] $VersionElement)
        New-Item -ItemType Directory -Path (Split-Path $Path) -Force | Out-Null
        Set-Content -Path $Path -Value @"
<?xml version="1.0" encoding="utf-8"?>
<ImportExportXml version="9.1.0.643" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <SolutionManifest>
    <UniqueName>MySolution</UniqueName>
    $VersionElement
    <Managed>2</Managed>
  </SolutionManifest>
</ImportExportXml>
"@
    }
}

Describe 'Get-DataverseSolutionVersion' {

    It 'should read a four-part version' {
        New-SolutionXml -Path "$TestDrive/four/Other/Solution.xml" -VersionElement '<Version>1.2.3.4</Version>'

        Get-DataverseSolutionVersion -Path "$TestDrive/four" | Should -Be ([version]'1.2.3.4')
    }

    It 'should read the two-part version that pac solution init creates' {
        New-SolutionXml -Path "$TestDrive/two/src/Other/Solution.xml" -VersionElement '<Version>1.0</Version>'

        Get-DataverseSolutionVersion -Path "$TestDrive/two" | Should -Be ([version]'1.0')
    }

    It 'should throw when the file has no Version element' {
        New-SolutionXml -Path "$TestDrive/none/Other/Solution.xml" -VersionElement ''

        { Get-DataverseSolutionVersion -Path "$TestDrive/none" } | Should -Throw "*has no 'SolutionManifest/Version' element*"
    }

    It 'should throw when the version is not a version number' {
        New-SolutionXml -Path "$TestDrive/bad/Other/Solution.xml" -VersionElement '<Version>one</Version>'

        { Get-DataverseSolutionVersion -Path "$TestDrive/bad" } | Should -Throw "*'one'*isn't a valid version number*"
    }
}
