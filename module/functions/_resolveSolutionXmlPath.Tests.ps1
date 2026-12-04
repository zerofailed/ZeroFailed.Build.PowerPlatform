# <copyright file="_resolveSolutionXmlPath.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
}

Describe '_resolveSolutionXmlPath' {

    BeforeEach {
        $unpacked = Join-Path $TestDrive 'unpacked'
        $project = Join-Path $TestDrive 'project'
        New-Item -ItemType Directory -Path (Join-Path $unpacked 'Other'), (Join-Path $project 'src/Other'), (Join-Path $TestDrive 'empty') -Force | Out-Null
        Set-Content -Path (Join-Path $unpacked 'Other/Solution.xml') -Value '<ImportExportXml />'
        Set-Content -Path (Join-Path $project 'src/Other/Solution.xml') -Value '<ImportExportXml />'
    }

    It 'should return the path of a Solution.xml file unchanged' {
        $file = Join-Path $unpacked 'Other/Solution.xml'

        _resolveSolutionXmlPath -Path $file | Should -Be $file
    }

    It 'should find Other/Solution.xml in a folder from pac solution unpack' {
        _resolveSolutionXmlPath -Path $unpacked | Should -Be (Join-Path $unpacked 'Other/Solution.xml')
    }

    It 'should find src/Other/Solution.xml in a folder from pac solution init or clone' {
        _resolveSolutionXmlPath -Path $project | Should -Be (Join-Path $project 'src/Other/Solution.xml')
    }

    It 'should throw when the folder has no Solution.xml' {
        { _resolveSolutionXmlPath -Path (Join-Path $TestDrive 'empty') } | Should -Throw "*has no 'Other/Solution.xml' or 'src/Other/Solution.xml'*"
    }
}
